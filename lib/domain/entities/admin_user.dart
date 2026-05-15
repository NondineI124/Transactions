import 'package:equatable/equatable.dart';

class AdminUser extends Equatable {
  final String id;
  final String name;
  final String hashedPin;

  const AdminUser({
    required this.id,
    required this.name,
    required this.hashedPin,
  });

  @override
  List<Object?> get props => [id, name, hashedPin];
}
