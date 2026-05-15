import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/design_system.dart';
import '../blocs/shop_management_bloc.dart';
import '../blocs/shop_management_state.dart';
import 'manage_group_screen.dart';

class ShopsScreen extends StatelessWidget {
  const ShopsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignSystem.background,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        title: const Text(
          'Shops',
          style: TextStyle(
            color: DesignSystem.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
      ),
      body: BlocBuilder<ShopManagementBloc, ShopManagementState>(
        builder: (context, state) {
          if (state is ShopLoading) {
            return const Center(
              child: CircularProgressIndicator(color: DesignSystem.emeraldGreen),
            );
          }

          if (state is ShopLoaded) {
            final shop = state.activeShop;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                GlassContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Active shop',
                        style: DesignSystem.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: DesignSystem.textLight,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        shop?.name.isNotEmpty == true ? shop!.name : 'Not set',
                        style: DesignSystem.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        shop == null ? 'No shop loaded' : 'ID: ${shop.id}',
                        style: DesignSystem.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.settings),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ManageGroupScreen(),
                              ),
                            );
                          },
                          label: const Text('Manage shop IDs'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }

          if (state is ShopError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  state.message,
                  style: DesignSystem.textTheme.bodyLarge?.copyWith(
                    color: Colors.red,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              GlassContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shops',
                      style: DesignSystem.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Create or restore a shop to manage admin shifts and shop IDs.',
                      style: DesignSystem.textTheme.bodyLarge?.copyWith(
                        color: DesignSystem.textLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

