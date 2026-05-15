import 'package:equatable/equatable.dart';
import 'transaction_entity.dart';

class ContactEntity extends Equatable {
  final String id;
  final String name;
  final String phoneNumber;
  final String validationPin;
  final List<TransactionEntity> transactions;

  const ContactEntity({
    required this.id,
    required this.name,
    this.phoneNumber = '',
    this.validationPin = '',
    this.transactions = const [],
  });

  @override
  List<Object?> get props => [id, name, phoneNumber, validationPin, transactions];
}
