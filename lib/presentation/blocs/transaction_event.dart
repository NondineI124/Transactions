import 'package:equatable/equatable.dart';

abstract class TransactionEvent extends Equatable {
  const TransactionEvent();

  @override
  List<Object?> get props => [];
}

class ProcessExtractionEvent extends TransactionEvent {
  final String rawContext;
  final String? parentDebtId;

  const ProcessExtractionEvent(this.rawContext, {this.parentDebtId});

  @override
  List<Object?> get props => [rawContext, parentDebtId];
}

class UpdatePendingTransactionEvent extends TransactionEvent {
  final double? amount;
  final String? currency;
  final String? itemName;
  final double? advancePaid;
  final String? dueDate;

  const UpdatePendingTransactionEvent({
    this.amount,
    this.currency,
    this.itemName,
    this.advancePaid,
    this.dueDate,
  });

  @override
  List<Object?> get props => [amount, currency, itemName, advancePaid, dueDate];
}

class ConfirmTransactionEvent extends TransactionEvent {
  final String managerPin;
  final String customerPin;

  const ConfirmTransactionEvent({this.managerPin = '', this.customerPin = ''});

  @override
  List<Object?> get props => [managerPin, customerPin];
}

class ConfirmRepaymentEvent extends TransactionEvent {
  final String managerPin;
  final String customerPin;
  final String parentDebtId;
  final String rawContext;
  final String currency;
  final double amount;

  const ConfirmRepaymentEvent({
    this.managerPin = '',
    this.customerPin = '',
    required this.parentDebtId,
    this.rawContext = '',
    required this.currency,
    required this.amount,
  });

  @override
  List<Object?> get props => [
    managerPin,
    customerPin,
    parentDebtId,
    rawContext,
    currency,
    amount,
  ];
}

class SetActiveContactEvent extends TransactionEvent {
  final String contactId;

  const SetActiveContactEvent({required this.contactId});

  @override
  List<Object?> get props => [contactId];
}

class SyncFailureEvent extends TransactionEvent {
  final String message;

  const SyncFailureEvent({required this.message});

  @override
  List<Object?> get props => [message];
}

class ResetTransactionEvent extends TransactionEvent {
  const ResetTransactionEvent();

  @override
  List<Object?> get props => [];
}
