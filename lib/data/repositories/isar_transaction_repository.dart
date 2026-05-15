import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import '../../domain/entities/contact_entity.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/repositories/i_transaction_repository.dart';
import '../models/contact_model.dart';
import '../models/transaction_model.dart';
import 'package:uuid/uuid.dart';

class IsarTransactionRepository implements ITransactionRepository {
  final Isar _isar;

  IsarTransactionRepository(this._isar);

  @override
  Stream<List<ContactEntity>> watchAllThreads() {
    return _isar.contactModels.where().watch(fireImmediately: true).asyncMap((
      models,
    ) async {
      for (final m in models) {
        await m.transactions.load();
      }
      return models.map((m) => m.toDomain()).toList();
    });
  }

  @override
  Stream<ContactEntity?> watchContactThread(String contactId) {
    return _isar.contactModels
        .filter()
        .uuidEqualTo(contactId)
        .watch(fireImmediately: true)
        .asyncMap((models) async {
          if (models.isEmpty) return null;
          final model = models.first;
          await model.transactions.load();
          return model.toDomain();
        });
  }

  @override
  Future<ContactEntity> createContact({
    required String name,
    String phoneNumber = '',
  }) async {
    final contact = ContactModel()
      ..uuid = const Uuid().v4()
      ..name = name.trim()
      ..phoneNumber = phoneNumber.trim();

    await _isar.writeTxn(() async {
      await _isar.contactModels.put(contact);
    });

    return contact.toDomain();
  }

  @override
  Future<void> saveTransaction({
    required String contactId,
    required TransactionEntity transaction,
  }) async {
    final model = TransactionModel.fromDomain(transaction);

    await _isar.writeTxn(() async {
      final contact = await _isar.contactModels
          .filter()
          .uuidEqualTo(contactId)
          .findFirst();
      if (contact == null) {
        throw Exception('Contact/Thread not found. Cannot save transaction.');
      }
      await _isar.transactionModels.put(model);
      contact.transactions.add(model);
      await contact.transactions.save();

      // CRITICAL REACTIVITY: Explicitly update contact to trigger stream emission
      await _isar.contactModels.put(contact);
    });
  }

  @override
  Future<void> saveValidatedDraft({
    required String contactId,
    required String managerPin,
    required String customerPin,
    required String rawIntent,
  }) async {
    // Determine hash signature offline
    final bytes = utf8.encode(managerPin + customerPin + rawIntent);
    final hashSignature = sha256.convert(bytes).toString();

    final id = const Uuid().v4();
    final model = TransactionModel()
      ..uuid = id
      ..syncStatus = SyncStatusModel.locallyValidated
      ..rawContext = rawIntent
      ..pinHashSignature = hashSignature
      ..isPaid = false
      ..advancePaid = 0.0
      ..balanceDue = 0.0;

    await _isar.writeTxn(() async {
      final contact = await _isar.contactModels
          .filter()
          .uuidEqualTo(contactId)
          .findFirst();
      if (contact != null) {
        await _isar.transactionModels.put(model);
        contact.transactions.add(model);
        await contact.transactions.save(); // Commits the IsarLink

        // CRITICAL REACTIVITY: Explicitly update contact to trigger stream emission
        await _isar.contactModels.put(contact);
      } else {
        throw Exception('Contact/Thread not found. Cannot save draft.');
      }
    });
  }

  @override
  Stream<List<TransactionEntity>> watchTransactions() {
    // CRITICAL REACTIVITY FIX: Ensure proper stream emission by using asyncMap
    // This allows transactions to be watched with full Isar change notifications
    return _isar.transactionModels
        .where()
        .watch(fireImmediately: true)
        .asyncMap((models) async {
          // Ensure all backlinkages are available
          return models.map((m) => m.toDomain()).toList();
        });
  }

  @override
  Future<List<TransactionEntity>> getPendingSyncQueue() async {
    final pendingModels = await _isar.transactionModels
        .filter()
        .syncStatusEqualTo(SyncStatusModel.locallyValidated)
        .findAll();

    return pendingModels.map((m) => m.toDomain()).toList();
  }

  @override
  Future<void> enrichPendingTransaction({
    required String transactionId,
    required TransactionEntity updatedTransaction,
  }) async {
    await _isar.writeTxn(() async {
      final existing = await _isar.transactionModels
          .filter()
          .uuidEqualTo(transactionId)
          .findFirst();
      if (existing == null) {
        throw Exception('Pending transaction not found for enrichment.');
      }

      existing.syncStatus = SyncStatusModel.aiEnriched;
      existing.rawContext = updatedTransaction.rawContext;
      existing.pinHashSignature = updatedTransaction.pinHashSignature;
      existing.isSynced = updatedTransaction.isSynced;
      existing.isPaid = updatedTransaction.isPaid;
      existing.advancePaid = updatedTransaction.advancePaid;
      existing.balanceDue = updatedTransaction.balanceDue;
      existing.createdAt = updatedTransaction.createdAt;
      existing.parentDebtId = updatedTransaction.parentDebtId;

      if (updatedTransaction.details is MonetaryDetails) {
        existing.itemData = null;
        existing.monetaryData ??= MonetaryDetailsModel();
        existing.monetaryData!
          ..amount = (updatedTransaction.details as MonetaryDetails).amount
          ..currency = (updatedTransaction.details as MonetaryDetails).currency;
      } else if (updatedTransaction.details is ItemDetails) {
        existing.monetaryData = null;
        existing.itemData ??= ItemDetailsModel();
        final item = updatedTransaction.details as ItemDetails;
        existing.itemData!
          ..itemName = item.itemName
          ..quantity = item.quantity
          ..unit = item.unit;
      }

      await _isar.transactionModels.put(existing);
    });
  }

  /// Save a repayment/payment transaction and update the parent debt's balance.
  ///
  /// RELATIONAL MODEL: When a payment is made:
  /// 1. Save the repayment transaction (type=repayment, parentDebtId=debt.id)
  /// 2. Update parent debt's balanceDue: newBalance = oldBalance - paymentAmount
  /// 3. Put both transactions to trigger reactive updates
  @override
  Future<void> saveRepayment({
    required String contactId,
    required TransactionEntity repaymentTransaction,
    required String parentDebtId,
  }) async {
    await _isar.writeTxn(() async {
      // Get the contact
      final contact = await _isar.contactModels
          .filter()
          .uuidEqualTo(contactId)
          .findFirst();
      if (contact == null) {
        throw Exception('Contact not found for repayment.');
      }

      // Get the parent debt transaction
      final parentDebt = await _isar.transactionModels
          .filter()
          .uuidEqualTo(parentDebtId)
          .findFirst();
      if (parentDebt == null) {
        throw Exception('Parent debt transaction not found.');
      }

      // Extract payment amount (absolute value since repayments are negative)
      final paymentAmount = (repaymentTransaction.details is MonetaryDetails)
          ? (repaymentTransaction.details as MonetaryDetails).amount.abs()
          : 0.0;

      // Update parent debt balance: subtract payment amount, clamp to 0
      final updatedBalance = (parentDebt.balanceDue - paymentAmount).clamp(
        0.0,
        double.infinity,
      );
      parentDebt.balanceDue = updatedBalance;

      // If balance is now 0, mark as paid
      if (updatedBalance == 0.0) {
        parentDebt.isPaid = true;
      }

      // Save the repayment transaction
      final repaymentModel = TransactionModel.fromDomain(repaymentTransaction);
      repaymentModel.type = TransactionTypeModel.repayment;
      repaymentModel.parentDebtId = parentDebtId;

      await _isar.transactionModels.put(repaymentModel);
      await _isar.transactionModels.put(parentDebt);

      // Link repayment to contact
      contact.transactions.add(repaymentModel);
      await contact.transactions.save();

      // REACTIVITY FIX: Explicitly put contact to trigger stream emission
      await _isar.contactModels.put(contact);

      debugPrint(
        '[REPO] Saved repayment: ${repaymentModel.uuid} -> parent: $parentDebtId, '
        'payment: $paymentAmount, new balance: $updatedBalance',
      );
    });
  }
}
