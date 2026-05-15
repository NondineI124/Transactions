import 'package:equatable/equatable.dart';

class ShopEntity extends Equatable {
  final String id;
  final String name;
  final List<String> admins; // List of AdminUser IDs
  final String relaisLogHash;

  const ShopEntity({
    required this.id,
    required this.name,
    required this.admins,
    required this.relaisLogHash,
  });

  @override
  List<Object?> get props => [id, name, admins, relaisLogHash];
}
