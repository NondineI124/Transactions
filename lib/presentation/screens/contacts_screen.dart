import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/design_system.dart';
import '../../domain/entities/contact_entity.dart';
import '../../domain/repositories/i_transaction_repository.dart';

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryProvider.of<ITransactionRepository>(context);

    return Scaffold(
      backgroundColor: DesignSystem.background,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        title: const Text(
          'Contacts',
          style: TextStyle(
            color: DesignSystem.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
      ),
      body: StreamBuilder<List<ContactEntity>>(
        stream: repository.watchAllThreads(),
        builder: (context, snapshot) {
          final contacts = (snapshot.data ?? []).toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (contacts.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No contacts yet.',
                  style: DesignSystem.textTheme.bodyLarge?.copyWith(
                    color: DesignSystem.textLight,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: contacts.length,
            separatorBuilder: (context, index) => Divider(
              color: DesignSystem.textLight.withOpacity(0.15),
              height: 1,
            ),
            itemBuilder: (context, index) {
              final contact = contacts[index];
              return ListTile(
                title: Text(
                  contact.name,
                  style: DesignSystem.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  contact.phoneNumber.isNotEmpty
                      ? contact.phoneNumber
                      : 'No phone number',
                  style: DesignSystem.textTheme.bodyMedium,
                ),
                leading: CircleAvatar(
                  backgroundColor: DesignSystem.emeraldGreen.withOpacity(0.12),
                  child: Text(
                    _initial(contact.name),
                    style: const TextStyle(
                      color: DesignSystem.emeraldGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _initial(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }
}

