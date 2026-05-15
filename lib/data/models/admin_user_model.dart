import 'package:isar/isar.dart';
import '../../domain/entities/admin_user.dart';

part 'admin_user_model.g.dart';

@collection
class AdminUserModel {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String uuid;

  late String name;
  
  late String hashedPin;

  // Mapper
  AdminUser toDomain() {
    return AdminUser(
      id: uuid,
      name: name,
      hashedPin: hashedPin,
    );
  }

  static AdminUserModel fromDomain(AdminUser entity) {
    return AdminUserModel()
      ..uuid = entity.id
      ..name = entity.name
      ..hashedPin = entity.hashedPin;
  }
}
