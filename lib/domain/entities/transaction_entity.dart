import 'package:equatable/equatable.dart';

enum SyncStatus { offlineDraft, locallyValidated, aiEnriched }

/// Ledger transaction type:
/// - `debt` creates remaining balance (parent)
/// - `repayment` reduces the parent debt (child)
enum TransactionType { debt, repayment }

/// Details storage type used to decode embedded Isar objects.
enum TransactionDetailsType { monetary, itemBased }

abstract class TransactionDetails extends Equatable {
  const TransactionDetails();
}

class MonetaryDetails extends TransactionDetails {
  final double amount;
  final String currency;

  const MonetaryDetails({this.amount = 0.0, this.currency = ''});

  @override
  List<Object?> get props => [amount, currency];
}

class ItemDetails extends TransactionDetails {
  final String itemName;
  final double quantity;
  final String unit;

  const ItemDetails({this.itemName = '', this.quantity = 0.0, this.unit = ''});

  @override
  List<Object?> get props => [itemName, quantity, unit];
}

class TransactionEntity extends Equatable {
  final String id;
  final SyncStatus syncStatus;
  final TransactionType type;
  final String? parentDebtId;
  final TransactionDetails? details;
  final String rawContext;
  final String pinHashSignature;
  final bool isSynced;
  final bool isPaid;
  final double advancePaid;
  final double balanceDue;
  final DateTime createdAt;

  const TransactionEntity({
    required this.id,
    this.syncStatus = SyncStatus.offlineDraft,
    this.type = TransactionType.debt,
    this.parentDebtId,
    this.details,
    this.rawContext = '',
    this.pinHashSignature = '',
    this.isSynced = false,
    this.isPaid = false,
    this.advancePaid = 0.0,
    this.balanceDue = 0.0,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [
    id,
    syncStatus,
    type,
    parentDebtId,
    details,
    rawContext,
    pinHashSignature,
    isSynced,
    isPaid,
    advancePaid,
    balanceDue,
    createdAt,
  ];
}
