import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/design_system.dart';
import '../blocs/shop_management_bloc.dart';
import '../blocs/shop_management_state.dart';
import '../blocs/shop_management_event.dart';

class ManageGroupScreen extends StatelessWidget {
  ManageGroupScreen({super.key});

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _newPinController = TextEditingController();
  final TextEditingController _activePinController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignSystem.background,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        title: const Text(
          'Manage Group',
          style: TextStyle(
            color: DesignSystem.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: DesignSystem.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: BlocBuilder<ShopManagementBloc, ShopManagementState>(
        builder: (context, state) {
          if (state is ShopLoaded) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Shop: ${state.activeShop?.name ?? ''}',
                    style: DesignSystem.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 24),

                  Text(
                    'Current Admins',
                    style: DesignSystem.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),

                  // List of admins
                  GlassContainer(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: state.admins.length,
                      separatorBuilder: (_, _) => Divider(
                        color: DesignSystem.textLight.withOpacity(0.2),
                        height: 1,
                      ),
                      itemBuilder: (context, index) {
                        final admin = state.admins[index];
                        final isActive = admin.id == state.activeAdmin?.id;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isActive
                                ? DesignSystem.emeraldGreen
                                : DesignSystem.textLight.withOpacity(0.2),
                            child: Icon(
                              Icons.person,
                              color: isActive
                                  ? DesignSystem.white
                                  : DesignSystem.textDark,
                            ),
                          ),
                          title: Text(
                            admin.name,
                            style: DesignSystem.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: isActive
                              ? Text(
                                  'Active Shift currently',
                                  style: DesignSystem.textTheme.bodyMedium
                                      ?.copyWith(
                                        color: DesignSystem.emeraldGreen,
                                      ),
                                )
                              : null,
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 40),
                  Text(
                    'Invite New Admin',
                    style: DesignSystem.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),

                  // Invite Form
                  GlassContainer(
                    child: Column(
                      children: [
                        TextField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            labelText: 'New Admin Name',
                            labelStyle: DesignSystem.textTheme.bodyMedium,
                            enabledBorder: const UnderlineInputBorder(
                              borderSide: BorderSide(
                                color: DesignSystem.textLight,
                              ),
                            ),
                            focusedBorder: const UnderlineInputBorder(
                              borderSide: BorderSide(
                                color: DesignSystem.emeraldGreen,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _newPinController,
                          keyboardType: TextInputType.number,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: 'New Admin PIN',
                            labelStyle: DesignSystem.textTheme.bodyMedium,
                            enabledBorder: const UnderlineInputBorder(
                              borderSide: BorderSide(
                                color: DesignSystem.textLight,
                              ),
                            ),
                            focusedBorder: const UnderlineInputBorder(
                              borderSide: BorderSide(
                                color: DesignSystem.emeraldGreen,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _activePinController,
                          keyboardType: TextInputType.number,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: 'Your PIN (Active Admin) to authorize',
                            labelStyle: DesignSystem.textTheme.bodyMedium,
                            enabledBorder: const UnderlineInputBorder(
                              borderSide: BorderSide(
                                color: DesignSystem.textLight,
                              ),
                            ),
                            focusedBorder: const UnderlineInputBorder(
                              borderSide: BorderSide(
                                color: DesignSystem.emeraldGreen,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              context.read<ShopManagementBloc>().add(
                                InviteAdminEvent(
                                  newAdminName: _nameController.text,
                                  newAdminPin: _newPinController.text,
                                  activeAdminPin: _activePinController.text,
                                ),
                              );
                              _nameController.clear();
                              _newPinController.clear();
                              _activePinController.clear();
                            },
                            child: const Text('Add Admin'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          return const Center(child: CircularProgressIndicator());
        },
      ),
    );
  }
}
