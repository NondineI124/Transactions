import 'package:isar/isar.dart';
import '../../domain/entities/shop_entity.dart';

part 'shop_model.g.dart';

@collection
class ShopModel {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String uuid;

  late String name;

  late List<String> admins;

  late String relaisLogHash;

  // Mapper
  ShopEntity toDomain() {
    return ShopEntity(
      id: uuid,
      name: name,
      admins: admins,
      relaisLogHash: relaisLogHash,
    );
  }

  static ShopModel fromDomain(ShopEntity entity) {
    return ShopModel()
      ..uuid = entity.id
      ..name = entity.name
      ..admins = entity.admins
      ..relaisLogHash = entity.relaisLogHash;
  }
}
