import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/theme/design_system.dart';
import '../../domain/entities/contact_entity.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/repositories/i_transaction_repository.dart';
import '../blocs/transaction_bloc.dart';
import '../blocs/transaction_event.dart';
import 'transaction_form.dart';

class ThreadDetailScreen extends StatefulWidget {
  final String contactId;

  const ThreadDetailScreen({super.key, required this.contactId});

  @override
  State<ThreadDetailScreen> createState() => _ThreadDetailScreenState();
}

class _ThreadDetailScreenState extends State<ThreadDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  bool _setActiveContact = false;
  bool _showUnpaidOnly = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_setActiveContact) {
      context.read<TransactionBloc>().add(
        SetActiveContactEvent(contactId: widget.contactId),
      );
      _setActiveContact = true;
    }

    final repository = RepositoryProvider.of<ITransactionRepository>(context);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        actions: [
          IconButton(
            tooltip: _showUnpaidOnly ? 'Show all' : 'Show unpaid only',
            icon: Icon(
              _showUnpaidOnly ? Icons.filter_alt_off : Icons.filter_alt,
              color: DesignSystem.white,
            ),
            onPressed: () {
              setState(() {
                _showUnpaidOnly = !_showUnpaidOnly;
              });
            },
          ),
        ],
        title: StreamBuilder<ContactEntity?>(
          stream: repository.watchContactThread(widget.contactId),
          builder: (context, snapshot) {
            final contact = snapshot.data;
            final balance = contact == null
                ? 0.0
                : _calculateContactBalance(contact);
            final balanceLabel = NumberFormat.currency(
              symbol: 'CDF ',
            ).format(balance.abs());
            final statusText = balance >= 0 ? 'They owe me' : 'I owe them';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  contact?.name ?? 'Thread',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  '$statusText • $balanceLabel',
                  style: DesignSystem.textTheme.bodyMedium?.copyWith(
                    fontSize: 12,
                    color: DesignSystem.white.withOpacity(0.9),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      backgroundColor: DesignSystem.background,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const ConnectivityWatcher(),
            Expanded(
              child: StreamBuilder<ContactEntity?>(
                stream: repository.watchContactThread(widget.contactId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final contact = snapshot.data;
                  if (contact == null) {
                    return const Center(child: Text('Thread not found.'));
                  }

                  final debts = contact.transactions
                      .where((t) => t.type == TransactionType.debt)
                      .toList();
                  final repayments = contact.transactions
                      .where((t) => t.type == TransactionType.repayment)
                      .toList();

                  final repaymentsByParent =
                      <String, List<TransactionEntity>>{};
                  for (final repayment in repayments) {
                    if (repayment.parentDebtId != null) {
                      repaymentsByParent
                          .putIfAbsent(repayment.parentDebtId!, () => [])
                          .add(repayment);
                    }
                  }

                  final visibleDebts = _showUnpaidOnly
                      ? debts.where((debt) => debt.balanceDue > 0).toList()
                      : debts;
                  visibleDebts.sort(
                    (a, b) => b.createdAt.compareTo(a.createdAt),
                  );

                  final displayWidgets = <Widget>[];
                  for (final debt in visibleDebts) {
                    displayWidgets.add(
                      _ChatBubble(
                        transaction: debt,
                        isMe: _transactionIsManagerSide(debt),
                        onTap: debt.balanceDue > 0
                            ? () => _openPaymentForm(context, debt.id)
                            : null,
                        label: debt.balanceDue > 0
                            ? 'Tap to record payment'
                            : 'Settled',
                      ),
                    );

                    final childPayments = repaymentsByParent[debt.id];
                    if (childPayments != null && !_showUnpaidOnly) {
                      childPayments.sort(
                        (a, b) => b.createdAt.compareTo(a.createdAt),
                      );
                      for (final repayment in childPayments) {
                        displayWidgets.add(
                          _ChatBubble(
                            transaction: repayment,
                            isMe: _transactionIsManagerSide(repayment),
                            isChild: true,
                            parentDebtId: debt.id,
                          ),
                        );
                      }
                    }
                  }

                  final orphanRepayments = repayments
                      .where(
                        (r) =>
                            r.parentDebtId == null ||
                            debts.every((debt) => debt.id != r.parentDebtId),
                      )
                      .toList();

                  if (!_showUnpaidOnly && orphanRepayments.isNotEmpty) {
                    displayWidgets.add(
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Text(
                          'Unlinked payments',
                          style: DesignSystem.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: DesignSystem.emeraldGreen,
                          ),
                        ),
                      ),
                    );
                    for (final repayment in orphanRepayments) {
                      displayWidgets.add(
                        _ChatBubble(
                          transaction: repayment,
                          isMe: _transactionIsManagerSide(repayment),
                          isChild: true,
                        ),
                      );
                    }
                  }

                  if (displayWidgets.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          _showUnpaidOnly
                              ? 'No unpaid debts in this thread.'
                              : 'Start your first transaction with ${contact.name}.',
                          style: DesignSystem.textTheme.bodyLarge?.copyWith(
                            color: DesignSystem.textDark,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    itemCount: displayWidgets.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 0),
                    itemBuilder: (context, index) => displayWidgets[index],
                  );
                },
              ),
            ),
            const Divider(height: 1),
            _buildInputBar(context),
          ],
        ),
      ),
    );
  }

  bool _transactionIsManagerSide(TransactionEntity transaction) {
    if (transaction.details is MonetaryDetails) {
      final details = transaction.details as MonetaryDetails;
      return details.amount < 0;
    }
    return false;
  }

  Widget _buildInputBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _openSecurityOverlay(context),
              decoration: InputDecoration(
                hintText: 'Record a new transaction...',
                hintStyle: DesignSystem.textTheme.bodyMedium,
                filled: true,
                fillColor: DesignSystem.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            radius: 24,
            backgroundColor: DesignSystem.emeraldGreen,
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white),
              onPressed: () => _openSecurityOverlay(context),
            ),
          ),
        ],
      ),
    );
  }

  double _calculateContactBalance(ContactEntity contact) {
    final debts = contact.transactions
        .where((t) => t.type == TransactionType.debt)
        .toList();
    final orphanRepayments = contact.transactions.where((t) {
      return t.type == TransactionType.repayment &&
          (t.parentDebtId == null ||
              debts.every((debt) => debt.id != t.parentDebtId));
    }).toList();

    final debtBalance = debts.fold<double>(0.0, (sum, debt) {
      return sum + debt.balanceDue;
    });

    final orphanBalance = orphanRepayments.fold<double>(0.0, (sum, repayment) {
      if (repayment.details is MonetaryDetails) {
        return sum + (repayment.details as MonetaryDetails).amount;
      }
      return sum;
    });

    return debtBalance + orphanBalance;
  }

  void _openPaymentForm(BuildContext context, String parentDebtId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return BlocProvider.value(
          value: context.read<TransactionBloc>(),
          child: TransactionForm(
            contactId: widget.contactId,
            parentDebtId: parentDebtId,
          ),
        );
      },
    );
  }

  void _openSecurityOverlay(BuildContext context) {
    final rawIntent = _messageController.text.trim();
    if (rawIntent.isEmpty) return;

    _messageController.clear();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return BlocProvider.value(
          value: context.read<TransactionBloc>(),
          child: TransactionForm(
            contactId: widget.contactId,
            initialText: rawIntent,
          ),
        );
      },
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final TransactionEntity transaction;
  final bool isMe;
  final bool isChild;
  final String? parentDebtId;
  final VoidCallback? onTap;
  final String? label;

  const _ChatBubble({
    required this.transaction,
    required this.isMe,
    this.isChild = false,
    this.parentDebtId,
    this.onTap,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isPaid = transaction.isPaid;
    final baseBackground = isMe ? DesignSystem.bananaGold : DesignSystem.white;
    final unpaidBorderColor = DesignSystem.textLight.withOpacity(0.22);
    final background = isPaid
        ? baseBackground.withOpacity(0.6)
        : (isMe ? baseBackground.withOpacity(0.95) : baseBackground);
    final alignment = isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(isMe ? 18 : 4),
      bottomRight: Radius.circular(isMe ? 4 : 18),
    );
    final paymentIcon = isPaid ? Icons.done_all : Icons.check;
    final paymentIconColor = isPaid ? Colors.green : DesignSystem.textLight;
    final amountLabel = transaction.details is MonetaryDetails
        ? NumberFormat.currency(
            symbol: 'CDF ',
          ).format((transaction.details as MonetaryDetails).amount)
        : 'Item';
    final timeLabel = DateFormat.jm().format(transaction.createdAt);
    final childPadding = isChild
        ? const EdgeInsets.only(left: 28.0)
        : EdgeInsets.zero;

    return Padding(
      padding: EdgeInsets.fromLTRB(childPadding.left + 14, 6, 14, 6),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          Flexible(
            child: InkWell(
              borderRadius: borderRadius,
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOut,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: borderRadius,
                  border: isPaid
                      ? null
                      : Border.all(color: unpaidBorderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: alignment,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(paymentIcon, size: 18, color: paymentIconColor),
                        const SizedBox(width: 8),
                        Text(
                          amountLabel,
                          style: DesignSystem.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      transaction.rawContext.isEmpty
                          ? transaction.type == TransactionType.repayment
                                ? 'Repayment recorded'
                                : 'Debt recorded'
                          : transaction.rawContext,
                      style: DesignSystem.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 10),
                    if (transaction.type == TransactionType.repayment &&
                        parentDebtId != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.link,
                            size: 14,
                            color: DesignSystem.emeraldGreen,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Matched with debt',
                            style: DesignSystem.textTheme.bodySmall?.copyWith(
                              color: DesignSystem.emeraldGreen,
                            ),
                          ),
                        ],
                      ),
                    if (label != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        label!,
                        style: DesignSystem.textTheme.bodySmall?.copyWith(
                          color: DesignSystem.textLight,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          timeLabel,
                          style: DesignSystem.textTheme.bodyMedium?.copyWith(
                            color: DesignSystem.textLight,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ConnectivityWatcher extends StatefulWidget {
  const ConnectivityWatcher({super.key});

  @override
  State<ConnectivityWatcher> createState() => _ConnectivityWatcherState();
}

class _ConnectivityWatcherState extends State<ConnectivityWatcher> {
  final Connectivity _connectivity = Connectivity();
  ConnectivityResult _status = ConnectivityResult.none;
  StreamSubscription<ConnectivityResult>? _subscription;

  @override
  void initState() {
    super.initState();
    _connectivity.checkConnectivity().then((value) {
      setState(() {
        _status = value;
      });
    });
    _subscription = _connectivity.onConnectivityChanged.listen((value) {
      setState(() {
        _status = value;
      });
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = _status != ConnectivityResult.none;
    return Container(
      width: double.infinity,
      color: isOnline ? DesignSystem.emeraldGreen : Colors.red,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            isOnline ? 'Connected' : 'Offline',
            style: DesignSystem.textTheme.bodyMedium?.copyWith(
              color: DesignSystem.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          Icon(
            isOnline ? Icons.wifi : Icons.wifi_off,
            color: DesignSystem.white,
            size: 18,
          ),
        ],
      ),
    );
  }
}
