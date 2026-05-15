import 'package:equatable/equatable.dart';
import '../../../domain/entities/shop_entity.dart';
import '../../../domain/entities/admin_user.dart';

abstract class ShopManagementState extends Equatable {
  const ShopManagementState();

  @override
  List<Object?> get props => [];
}

class ShopInitial extends ShopManagementState {}

class ShopLoading extends ShopManagementState {}

class ShopLoaded extends ShopManagementState {
  final ShopEntity? activeShop;
  final AdminUser? activeAdmin;
  final List<AdminUser> admins;
  
  // Shift status string according to business rule (e.g., "Active Shift: [Manager Name] since [Time]")
  final String shiftStatus;

  const ShopLoaded({
    this.activeShop,
    this.activeAdmin,
    this.admins = const [],
    this.shiftStatus = 'No active shift',
  });

  @override
  List<Object?> get props => [activeShop, activeAdmin, admins, shiftStatus];

  ShopLoaded copyWith({
    ShopEntity? activeShop,
    AdminUser? activeAdmin,
    List<AdminUser>? admins,
    String? shiftStatus,
  }) {
    return ShopLoaded(
      activeShop: activeShop ?? this.activeShop,
      activeAdmin: activeAdmin ?? this.activeAdmin,
      admins: admins ?? this.admins,
      shiftStatus: shiftStatus ?? this.shiftStatus,
    );
  }
}

class ShopError extends ShopManagementState {
  final String message;

  const ShopError(this.message);

  @override
  List<Object> get props => [message];
}
