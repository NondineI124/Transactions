import 'package:equatable/equatable.dart';

abstract class ShopManagementEvent extends Equatable {
  const ShopManagementEvent();

  @override
  List<Object?> get props => [];
}

class CreateShopEvent extends ShopManagementEvent {
  final String shopName;
  final String creatorName;
  final String creatorPin;

  const CreateShopEvent({
    required this.shopName,
    required this.creatorName,
    required this.creatorPin,
  });

  @override
  List<Object> get props => [shopName, creatorName, creatorPin];
}

class InviteAdminEvent extends ShopManagementEvent {
  final String newAdminName;
  final String newAdminPin;
  final String activeAdminPin; // Needed for validation

  const InviteAdminEvent({
    required this.newAdminName,
    required this.newAdminPin,
    required this.activeAdminPin,
  });

  @override
  List<Object> get props => [newAdminName, newAdminPin, activeAdminPin];
}

class LoadInitialShopEvent extends ShopManagementEvent {
  const LoadInitialShopEvent();

  @override
  List<Object> get props => [];
}

class ShiftoverEvent extends ShopManagementEvent {
  final String incomingAdminId;
  final String outgoingPin;
  final String incomingPin;

  const ShiftoverEvent({
    required this.incomingAdminId,
    required this.outgoingPin,
    required this.incomingPin,
  });

  @override
  List<Object> get props => [incomingAdminId, outgoingPin, incomingPin];
}
