import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/design_system.dart';
import '../../domain/repositories/i_transaction_repository.dart';
import '../../domain/entities/transaction_entity.dart';
import '../blocs/shop_management_bloc.dart';
import '../blocs/shop_management_state.dart';
import '../blocs/transaction_bloc.dart';
import 'create_transaction_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignSystem.background,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        title: const Text(
          'Keba Trust',
          style: TextStyle(
            color: DesignSystem.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: DesignSystem.white),
            onPressed: () {},
          ),
        ],
      ),
      body: BlocBuilder<ShopManagementBloc, ShopManagementState>(
        builder: (context, state) {
          if (state is ShopLoading) {
            return const Center(
              child: CircularProgressIndicator(
                color: DesignSystem.emeraldGreen,
              ),
            );
          } else if (state is ShopLoaded) {
            return _buildDashboardContent(context, state);
          } else if (state is ShopError) {
            return Center(
              child: Text(
                state.message,
                style: const TextStyle(color: Colors.red),
              ),
            );
          }
          return const Center(
            child: Text('No Active Shop. Please Create or Join one.'),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => BlocProvider.value(
                value: context.read<TransactionBloc>(),
                child: const CreateTransactionScreen(),
              ),
            ),
          );
        },
        backgroundColor: DesignSystem.bananaGold,
        child: const Icon(Icons.add, color: DesignSystem.textDark),
      ),
    );
  }

  Widget _buildDashboardContent(BuildContext context, ShopLoaded state) {
    final transactionRepository = RepositoryProvider.of<ITransactionRepository>(
      context,
    );
    return StreamBuilder<List<TransactionEntity>>(
      stream: transactionRepository.watchTransactions(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final transactions = snapshot.data ?? [];
        final recentTransactions = transactions.reversed.toList();
        final unpaid = transactions.where((t) => !t.isPaid).toList();

        // RELATIONAL ACCOUNTING MODEL:
        // Total Receivables MUST sum only 'balanceDue' from transactions where 'isPaid == false' and type == debt.
        // Payments (repayments) are children that reduce parent debt, not added separately.
        // This ensures no double-counting: ParentDebt - SUM(ChildrenPayments) = Final Balance

        // Step 1: Get all debt-type transactions (parents) that are unpaid
        final debtTransactions = unpaid
            .where((t) => t.type == TransactionType.debt)
            .toList();

        // Step 2: For each debt, calculate its final balance: balanceDue - sum of all payments
        final Map<String, double> debtBalances = {};
        for (final debt in debtTransactions) {
          final paymentChildrenForDebt = unpaid
              .where(
                (t) =>
                    t.type == TransactionType.repayment &&
                    t.parentDebtId == debt.id,
              )
              .toList();

          final totalPaymentsForDebt = paymentChildrenForDebt.fold<double>(
            0.0,
            (sum, payment) {
              if (payment.details is MonetaryDetails) {
                return sum + (payment.details as MonetaryDetails).amount.abs();
              }
              return sum;
            },
          );

          final finalBalance = debt.balanceDue - totalPaymentsForDebt;
          debtBalances[debt.id] = finalBalance.clamp(0.0, double.infinity);
        }

        final totalReceivables = debtBalances.values.fold<double>(0.0, (
          sum,
          balance,
        ) {
          return sum + (balance > 0 ? balance : 0.0);
        });

        // No separate "totalDebts" since payments reduce parent, not add new debts
        final totalDebts = 0.0;
        final netTotalDebt = totalReceivables;

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: DesignSystem.emeraldGreen.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: DesignSystem.emeraldGreen.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user,
                      color: DesignSystem.emeraldGreen,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        state.shiftStatus,
                        style: DesignSystem.textTheme.bodyMedium?.copyWith(
                          color: DesignSystem.emeraldGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Text('Overview', style: DesignSystem.textTheme.headlineMedium),
              const SizedBox(height: 16),

              GlassContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Receivables',
                          style: DesignSystem.textTheme.bodyMedium,
                        ),
                        const Icon(
                          Icons.account_balance_wallet,
                          color: DesignSystem.emeraldGreen,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '\$${totalReceivables.toStringAsFixed(2)}',
                      style: DesignSystem.textTheme.displayLarge?.copyWith(
                        color: DesignSystem.emeraldGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      unpaid.isEmpty
                          ? 'No unpaid balances yet'
                          : '${unpaid.length} unpaid • ${recentTransactions.length} total',
                      style: DesignSystem.textTheme.bodyMedium?.copyWith(
                        color: unpaid.isEmpty
                            ? DesignSystem.textDark
                            : Colors.green,
                      ),
                    ),
                    if (totalDebts > 0) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total Debts',
                            style: DesignSystem.textTheme.bodyMedium,
                          ),
                          Text(
                            '\$${totalDebts.toStringAsFixed(2)}',
                            style: DesignSystem.textTheme.bodyLarge?.copyWith(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Net Total Debt',
                            style: DesignSystem.textTheme.bodyMedium,
                          ),
                          Text(
                            '\$${netTotalDebt.toStringAsFixed(2)}',
                            style: DesignSystem.textTheme.bodyLarge?.copyWith(
                              color: netTotalDebt >= 0
                                  ? DesignSystem.emeraldGreen
                                  : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 32),

              Text(
                'Daily Activity',
                style: DesignSystem.textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),

              GlassContainer(
                padding: const EdgeInsets.all(0),
                child: transactions.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: Text(
                            'No transactions yet. Tap + to start.',
                            style: DesignSystem.textTheme.bodyLarge?.copyWith(
                              color: DesignSystem.textDark,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: recentTransactions.length,
                        separatorBuilder: (_, _) => Divider(
                          color: DesignSystem.textLight.withOpacity(0.2),
                          height: 1,
                        ),
                        itemBuilder: (context, index) {
                          final transaction = recentTransactions[index];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            leading: CircleAvatar(
                              backgroundColor: DesignSystem.bananaGold
                                  .withOpacity(0.2),
                              child: const Icon(
                                Icons.shopping_bag,
                                color: DesignSystem.textDark,
                              ),
                            ),
                            title: Text(
                              _transactionTitle(transaction),
                              style: DesignSystem.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              _transactionSubtitle(transaction),
                              style: DesignSystem.textTheme.bodyMedium
                                  ?.copyWith(color: DesignSystem.emeraldGreen),
                            ),
                            trailing: Text(
                              '\$${_transactionAmount(transaction).toStringAsFixed(2)}',
                              style: DesignSystem.textTheme.bodyLarge?.copyWith(
                                color: DesignSystem.emeraldGreen,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _transactionTitle(TransactionEntity transaction) {
    if (transaction.details is MonetaryDetails) {
      final details = transaction.details as MonetaryDetails;
      return '${details.currency} ${details.amount.toStringAsFixed(2)}';
    }
    final context = transaction.rawContext.trim();
    return context.isNotEmpty ? context : 'Transaction';
  }

  String _transactionSubtitle(TransactionEntity transaction) {
    final raw = transaction.rawContext.trim();
    if (raw.isEmpty) {
      return 'No transaction details available';
    }
    return raw.length > 60 ? '${raw.substring(0, 60)}…' : raw;
  }

  double _transactionAmount(TransactionEntity transaction) {
    if (transaction.type == TransactionType.debt) {
      return transaction.balanceDue;
    }
    if (transaction.details is MonetaryDetails) {
      return (transaction.details as MonetaryDetails).amount;
    }
    return 0.0;
  }
}
