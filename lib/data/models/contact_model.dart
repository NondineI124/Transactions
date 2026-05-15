import 'package:isar/isar.dart';
import 'transaction_model.dart';
import '../../domain/entities/contact_entity.dart';

part 'contact_model.g.dart';

@collection
class ContactModel {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  String uuid = '';

  String name = '';
  String phoneNumber = '';
  String validationPin = '';

  final transactions = IsarLinks<TransactionModel>();

  ContactEntity toDomain() {
    return ContactEntity(
      id: uuid.isNotEmpty ? uuid : 'UNKNOWN_ID',
      name: name,
      phoneNumber: phoneNumber,
      validationPin: validationPin,
      transactions: transactions.map((t) => t.toDomain()).toList(),
    );
  }

  static ContactModel fromDomain(ContactEntity entity) {
    final model = ContactModel()
      ..uuid = entity.id
      ..name = entity.name
      ..phoneNumber = entity.phoneNumber
      ..validationPin = entity.validationPin;

    for (final transaction in entity.transactions) {
      try {
        model.transactions.add(TransactionModel.fromDomain(transaction));
      } catch (_) {
        // Defensive mapping: ignore malformed transaction items.
      }
    }

    return model;
  }
}
