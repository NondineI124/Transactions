import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/hash_util.dart';
import '../../domain/entities/admin_user.dart';
import '../../domain/entities/shop_entity.dart';
import '../../domain/repositories/i_shop_repository.dart';
import 'shop_management_event.dart';
import 'shop_management_state.dart';

class ShopManagementBloc
    extends Bloc<ShopManagementEvent, ShopManagementState> {
  final IShopRepository _repository;
  final _uuid = const Uuid();

  ShopManagementBloc({required IShopRepository repository})
    : _repository = repository,
      super(ShopInitial()) {
    on<LoadInitialShopEvent>(_onLoadInitialShop);
    on<CreateShopEvent>(_onCreateShop);
    on<InviteAdminEvent>(_onInviteAdmin);
    on<ShiftoverEvent>(_onShiftover);
  }

  Future<void> _onCreateShop(
    CreateShopEvent event,
    Emitter<ShopManagementState> emit,
  ) async {
    emit(ShopLoading());
    try {
      final hashedPin = HashUtil.hashPin(event.creatorPin);
      final adminId = _uuid.v4();
      final admin = AdminUser(
        id: adminId,
        name: event.creatorName,
        hashedPin: hashedPin,
      );

      final timestamp = DateTime.now();
      final shiftHash = HashUtil.generateRelaisHash(
        previousShiftHash: 'GENESIS',
        outgoingAdminPinHash: hashedPin,
        incomingAdminPinHash: hashedPin,
        timestamp: timestamp,
      );

      final shopId = _uuid.v4();
      final shop = ShopEntity(
        id: shopId,
        name: event.shopName,
        admins: [adminId],
        relaisLogHash: shiftHash,
      );

      await _repository.saveAdmin(admin);
      await _repository.saveShop(shop);

      final currentTime =
          "${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}";
      emit(
        ShopLoaded(
          activeShop: shop,
          activeAdmin: admin,
          admins: [admin],
          shiftStatus: 'Active Shift: ${admin.name} since $currentTime',
        ),
      );
    } catch (e) {
      emit(ShopError('Failed to create shop: $e'));
    }
  }

  Future<void> _onInviteAdmin(
    InviteAdminEvent event,
    Emitter<ShopManagementState> emit,
  ) async {
    final currentState = state;
    if (currentState is ShopLoaded && currentState.activeShop != null) {
      final activeAdminPinHash = HashUtil.hashPin(event.activeAdminPin);
      if (currentState.activeAdmin?.hashedPin != activeAdminPinHash) {
        emit(const ShopError('Unauthorized: Active admin PIN incorrect.'));
        emit(currentState);
        return;
      }

      final newAdminHashedPin = HashUtil.hashPin(event.newAdminPin);
      final newAdminId = _uuid.v4();
      final newAdmin = AdminUser(
        id: newAdminId,
        name: event.newAdminName,
        hashedPin: newAdminHashedPin,
      );

      final updatedAdmins = List<AdminUser>.from(currentState.admins)
        ..add(newAdmin);
      final updatedAdminIds = updatedAdmins.map((a) => a.id).toList();

      final updatedShop = ShopEntity(
        id: currentState.activeShop!.id,
        name: currentState.activeShop!.name,
        admins: updatedAdminIds,
        relaisLogHash: currentState.activeShop!.relaisLogHash,
      );

      try {
        await _repository.saveAdmin(newAdmin);
        await _repository.saveShop(updatedShop);
        emit(
          currentState.copyWith(activeShop: updatedShop, admins: updatedAdmins),
        );
      } catch (e) {
        emit(ShopError('Failed to invite admin: $e'));
      }
    } else {
      emit(const ShopError('Cannot invite admin: No active shop.'));
    }
  }

  Future<void> _onLoadInitialShop(
    LoadInitialShopEvent event,
    Emitter<ShopManagementState> emit,
  ) async {
    try {
      final shop = await _repository.getShop();
      if (shop == null) {
        return;
      }

      final admins = await _repository.getAdmins(shop.admins);
      final activeAdmin = admins.isNotEmpty ? admins.first : null;
      final shiftStatus = activeAdmin != null
          ? 'Restored shop: ${activeAdmin.name}'
          : 'Restored shop';

      emit(
        ShopLoaded(
          activeShop: shop,
          activeAdmin: activeAdmin,
          admins: admins,
          shiftStatus: shiftStatus,
        ),
      );
    } catch (e) {
      emit(ShopError('Failed to load saved shop: $e'));
    }
  }

  Future<void> _onShiftover(
    ShiftoverEvent event,
    Emitter<ShopManagementState> emit,
  ) async {
    final currentState = state;
    if (currentState is ShopLoaded && currentState.activeShop != null) {
      final outgoingPinHash = HashUtil.hashPin(event.outgoingPin);

      if (currentState.activeAdmin?.hashedPin != outgoingPinHash) {
        emit(const ShopError('Unauthorized: Outgoing admin PIN incorrect.'));
        emit(currentState);
        return;
      }

      final incomingAdmin = currentState.admins.firstWhere(
        (admin) => admin.id == event.incomingAdminId,
        orElse: () => throw Exception('Incoming admin not found'),
      );

      final incomingPinHash = HashUtil.hashPin(event.incomingPin);
      if (incomingAdmin.hashedPin != incomingPinHash) {
        emit(const ShopError('Unauthorized: Incoming admin PIN incorrect.'));
        emit(currentState);
        return;
      }

      final timestamp = DateTime.now();
      final newRelaisHash = HashUtil.generateRelaisHash(
        previousShiftHash: currentState.activeShop!.relaisLogHash,
        outgoingAdminPinHash: outgoingPinHash,
        incomingAdminPinHash: incomingPinHash,
        timestamp: timestamp,
      );

      final updatedShop = ShopEntity(
        id: currentState.activeShop!.id,
        name: currentState.activeShop!.name,
        admins: currentState.activeShop!.admins,
        relaisLogHash: newRelaisHash,
      );

      try {
        await _repository.saveShop(updatedShop);
        final currentTime =
            "${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}";

        emit(
          currentState.copyWith(
            activeShop: updatedShop,
            activeAdmin: incomingAdmin,
            shiftStatus:
                'Active Shift: ${incomingAdmin.name} since $currentTime',
          ),
        );
      } catch (e) {
        emit(ShopError('Failed to complete shiftover: $e'));
      }
    } else {
      emit(const ShopError('Cannot perform shiftover: No active shop.'));
    }
  }
}
