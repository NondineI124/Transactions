import 'package:isar/isar.dart';
import '../../domain/entities/admin_user.dart';
import '../../domain/entities/shop_entity.dart';
import '../../domain/repositories/i_shop_repository.dart';
import '../models/admin_user_model.dart';
import '../models/shop_model.dart';

class IsarShopRepository implements IShopRepository {
  final Isar _isar;

  IsarShopRepository(this._isar);

  @override
  Future<void> saveAdmin(AdminUser admin) async {
    final model = AdminUserModel.fromDomain(admin);
    await _isar.writeTxn(() async {
      await _isar.adminUserModels.put(model);
    });
  }

  @override
  Future<void> saveShop(ShopEntity shop) async {
    final model = ShopModel.fromDomain(shop);
    await _isar.writeTxn(() async {
      await _isar.shopModels.put(model);
    });
  }

  @override
  Future<ShopEntity?> getShop() async {
    final model = await _isar.shopModels.where().findFirst();
    return model?.toDomain();
  }

  @override
  Future<List<AdminUser>> getAdmins(List<String> ids) async {
    if (ids.isEmpty) {
      return [];
    }

    final models = await _isar.adminUserModels.where().findAll();
    return models
        .where((model) => ids.contains(model.uuid))
        .map((model) => model.toDomain())
        .toList();
  }
}
