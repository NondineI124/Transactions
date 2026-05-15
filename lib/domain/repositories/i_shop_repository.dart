import '../entities/admin_user.dart';
import '../entities/shop_entity.dart';

abstract class IShopRepository {
  Future<void> saveShop(ShopEntity shop);
  Future<ShopEntity?> getShop();
  Future<void> saveAdmin(AdminUser admin);
  Future<List<AdminUser>> getAdmins(List<String> ids);
}
