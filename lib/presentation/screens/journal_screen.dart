import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/design_system.dart';
import '../../domain/entities/contact_entity.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/repositories/i_transaction_repository.dart';
import '../blocs/transaction_bloc.dart';
import '../blocs/transaction_event.dart';
import 'thread_detail_screen.dart';

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  Stream<List<ContactEntity>>? _threadsStream;
  ITransactionRepository? _repository;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_threadsStream == null) {
      _repository = RepositoryProvider.of<ITransactionRepository>(context);
      _threadsStream = _repository!.watchAllThreads();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignSystem.background,
      body: StreamBuilder<List<ContactEntity>>(
        stream: _threadsStream,
        builder: (context, snapshot) {
          final threads = snapshot.data ?? [];
          final hasThreads = threads.isNotEmpty;
          final aggregateBalance = _calculateAggregateBalance(threads);

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                backgroundColor: DesignSystem.emeraldGreen,
                elevation: 0,
                expandedHeight: 96,
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
                  title: const Text(
                    'Global Health',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  child: _AggregateBalanceCard(balance: aggregateBalance),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 0,
                  ),
                  child: Text(
                    'Active Threads',
                    style: DesignSystem.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (!snapshot.hasData)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (!hasThreads)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyJournalWidget(),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final contact = threads[index];
                    return ContactTile(
                      contact: contact,
                      onTap: () {
                        context.read<TransactionBloc>().add(
                          SetActiveContactEvent(contactId: contact.id),
                        );
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ThreadDetailScreen(contactId: contact.id),
                          ),
                        );
                      },
                    );
                  }, childCount: threads.length),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 96)),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreateContactDialog(context),
        backgroundColor: DesignSystem.bananaGold,
        child: const Icon(Icons.add, color: DesignSystem.textDark),
      ),
    );
  }

  Future<void> _openCreateContactDialog(BuildContext context) async {
    if (_repository == null) return;
    final createdContact = await showDialog<ContactEntity>(
      context: context,
      builder: (context) {
        return _CreateContactDialog(repository: _repository!);
      },
    );

    if (createdContact != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Thread created for ${createdContact.name}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  double _calculateAggregateBalance(List<ContactEntity> contacts) {
    return contacts.fold(0.0, (sum, contact) {
      return sum + _calculateContactBalance(contact);
    });
  }

  double _calculateContactBalance(ContactEntity contact) {
    return contact.transactions.fold<double>(0.0, (sum, transaction) {
      if (transaction.details is MonetaryDetails) {
        final details = transaction.details as MonetaryDetails;
        return sum + details.amount;
      }
      return sum;
    });
  }
}

class _AggregateBalanceCard extends StatelessWidget {
  final double balance;

  const _AggregateBalanceCard({required this.balance});

  @override
  Widget build(BuildContext context) {
    final isPositive = balance >= 0;
    final displayColor = isPositive ? Colors.green : Colors.red;
    final formattedBalance = balance.abs().toStringAsFixed(2);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: DesignSystem.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Merchant Net',
              style: DesignSystem.textTheme.bodyLarge?.copyWith(
                color: DesignSystem.textDark,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '\$$formattedBalance',
                  style: DesignSystem.textTheme.headlineMedium?.copyWith(
                    color: displayColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Chip(
                  label: Text(
                    isPositive ? 'Owed' : 'In Debt',
                    style: DesignSystem.textTheme.bodyMedium?.copyWith(
                      color: isPositive
                          ? Colors.green.shade900
                          : Colors.red.shade900,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: (isPositive ? Colors.green : Colors.red)
                      .withOpacity(0.12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ContactTile extends StatelessWidget {
  final ContactEntity contact;
  final VoidCallback onTap;

  const ContactTile({super.key, required this.contact, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final netBalance = _calculateContactBalance(contact);
    final subtitle = _buildSubtitle(contact);
    final avatarColor = _colorForName(contact.name);

    return Material(
      color: DesignSystem.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: avatarColor,
                child: Text(
                  _initials(contact.name),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contact.name,
                      style: DesignSystem.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: DesignSystem.textTheme.bodyMedium?.copyWith(
                        color: DesignSystem.textLight,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Text(
                '\u20B5${netBalance.toStringAsFixed(2)}',
                style: DesignSystem.textTheme.bodyLarge?.copyWith(
                  color: netBalance >= 0 ? Colors.green : Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _calculateContactBalance(ContactEntity contact) {
    return contact.transactions.fold<double>(0.0, (sum, transaction) {
      if (transaction.details is MonetaryDetails) {
        final details = transaction.details as MonetaryDetails;
        return sum + details.amount;
      }
      return sum;
    });
  }

  String _buildSubtitle(ContactEntity contact) {
    if (contact.transactions.isEmpty) {
      return 'No transactions yet';
    }
    final latest = contact.transactions.last.rawContext.trim();
    if (latest.isEmpty) return 'No transaction details available';
    return latest.replaceAll('\n', ' ').trim();
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    final first = parts.first.substring(0, 1).toUpperCase();
    final second = parts.last.substring(0, 1).toUpperCase();
    return '$first$second';
  }

  Color _colorForName(String input) {
    final hash = input.codeUnits.fold<int>(0, (acc, code) => acc + code);
    final hue = (hash * 37) % 360;
    return HSLColor.fromAHSL(1, hue.toDouble(), 0.52, 0.64).toColor();
  }
}

class _CreateContactDialog extends StatefulWidget {
  final ITransactionRepository repository;

  const _CreateContactDialog({required this.repository});

  @override
  State<_CreateContactDialog> createState() => _CreateContactDialogState();
}

class _CreateContactDialogState extends State<_CreateContactDialog> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Thread'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'Contact or customer name',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _phoneController,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              hintText: '+243 123 456 789',
            ),
            keyboardType: TextInputType.phone,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _saveContact,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Create'),
        ),
      ],
    );
  }

  Future<void> _saveContact() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.isEmpty) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final contact = await widget.repository.createContact(
        name: name,
        phoneNumber: phone,
      );
      if (mounted) {
        Navigator.of(context).pop(contact);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to create thread.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
}

class EmptyJournalWidget extends StatelessWidget {
  const EmptyJournalWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 92,
            color: DesignSystem.textLight.withOpacity(0.4),
          ),
          const SizedBox(height: 24),
          Text(
            'No threads yet',
            style: DesignSystem.textTheme.headlineSmall?.copyWith(
              color: DesignSystem.textDark,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Create a thread and start recording your customer journal in one place.',
            style: DesignSystem.textTheme.bodyLarge?.copyWith(
              color: DesignSystem.textLight,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
