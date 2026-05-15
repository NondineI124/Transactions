import 'package:isar/isar.dart';
import '../../domain/entities/transaction_entity.dart';
import 'contact_model.dart';

part 'transaction_model.g.dart';

enum SyncStatusModel { offlineDraft, locallyValidated, aiEnriched }

/// Ledger transaction type stored in Isar.
enum TransactionTypeModel { debt, repayment }

/// Details storage type stored in Isar.
enum TransactionDetailsTypeModel { monetary, itemBased }

@embedded
class MonetaryDetailsModel {
  double amount = 0.0;
  String currency = '';
}

@embedded
class ItemDetailsModel {
  String itemName = '';
  double quantity = 0.0;
  String unit = '';
}

@collection
class TransactionModel {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  String uuid = '';

  @enumerated
  SyncStatusModel syncStatus = SyncStatusModel.offlineDraft;

  @enumerated
  TransactionTypeModel type = TransactionTypeModel.debt;

  @enumerated
  TransactionDetailsTypeModel detailsType =
      TransactionDetailsTypeModel.monetary;

  /// For repayment transactions only: points to the parent debt transaction uuid.
  @Index()
  String? parentDebtId;

  MonetaryDetailsModel? monetaryData;
  ItemDetailsModel? itemData;

  String rawContext = '';
  String pinHashSignature = '';
  bool isSynced = false;
  bool isPaid = false;
  double advancePaid = 0.0;
  double balanceDue = 0.0;
  DateTime createdAt = DateTime.now();

  @Backlink(to: 'transactions')
  final contact = IsarLink<ContactModel>();

  TransactionEntity toDomain() {
    TransactionDetails? details;
    try {
      if (detailsType == TransactionDetailsTypeModel.monetary &&
          monetaryData != null) {
        details = MonetaryDetails(
          amount: monetaryData!.amount,
          currency: monetaryData!.currency,
        );
      } else if (detailsType == TransactionDetailsTypeModel.itemBased &&
          itemData != null) {
        details = ItemDetails(
          itemName: itemData!.itemName,
          quantity: itemData!.quantity,
          unit: itemData!.unit,
        );
      }
    } catch (_) {
      // Defensive parsing: discard corrupted structured data rather than crashing
      details = null;
    }

    SyncStatus statusEnum;
    try {
      statusEnum = SyncStatus.values.firstWhere(
        (e) => e.name == syncStatus.name,
        orElse: () => SyncStatus.offlineDraft,
      );
    } catch (_) {
      statusEnum = SyncStatus.offlineDraft;
    }

    TransactionType typeEnum;
    try {
      typeEnum = TransactionType.values.firstWhere(
        (e) => e.name == type.name,
        orElse: () => TransactionType.debt,
      );
    } catch (_) {
      typeEnum = TransactionType.debt;
    }

    return TransactionEntity(
      id: uuid.isNotEmpty ? uuid : 'UNKNOWN_ID',
      syncStatus: statusEnum,
      type: typeEnum,
      parentDebtId: parentDebtId,
      details: details,
      rawContext: rawContext,
      pinHashSignature: pinHashSignature,
      isSynced: isSynced,
      isPaid: isPaid,
      advancePaid: advancePaid,
      balanceDue: balanceDue,
      createdAt: createdAt,
    );
  }

  static TransactionModel fromDomain(TransactionEntity entity) {
    SyncStatusModel statusModel;
    try {
      statusModel = SyncStatusModel.values.firstWhere(
        (e) => e.name == entity.syncStatus.name,
        orElse: () => SyncStatusModel.offlineDraft,
      );
    } catch (_) {
      statusModel = SyncStatusModel.offlineDraft;
    }

    TransactionTypeModel typeModel;
    try {
      typeModel = TransactionTypeModel.values.firstWhere(
        (e) => e.name == entity.type.name,
        orElse: () => TransactionTypeModel.debt,
      );
    } catch (_) {
      typeModel = TransactionTypeModel.debt;
    }

    final model = TransactionModel()
      ..uuid = entity.id
      ..syncStatus = statusModel
      ..type = typeModel
      ..parentDebtId = entity.parentDebtId
      ..rawContext = entity.rawContext
      ..pinHashSignature = entity.pinHashSignature
      ..isSynced = entity.isSynced
      ..isPaid = entity.isPaid
      ..advancePaid = entity.advancePaid
      ..balanceDue = entity.balanceDue
      ..createdAt = entity.createdAt;

    try {
      if (entity.details is MonetaryDetails) {
        final mDetails = entity.details as MonetaryDetails;
        model.detailsType = TransactionDetailsTypeModel.monetary;
        model.monetaryData = MonetaryDetailsModel()
          ..amount = mDetails.amount
          ..currency = mDetails.currency;
        model.itemData = null;
      } else if (entity.details is ItemDetails) {
        final iDetails = entity.details as ItemDetails;
        model.detailsType = TransactionDetailsTypeModel.itemBased;
        model.itemData = ItemDetailsModel()
          ..itemName = iDetails.itemName
          ..quantity = iDetails.quantity
          ..unit = iDetails.unit;
        model.monetaryData = null;
      }
    } catch (_) {
      // Defensive mapping
    }

    return model;
  }
}
