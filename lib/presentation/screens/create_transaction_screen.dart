import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/theme/design_system.dart';
import '../blocs/transaction_bloc.dart';
import '../blocs/transaction_event.dart';
import '../blocs/transaction_state.dart';
import 'edit_transaction_screen.dart';

class CreateTransactionScreen extends StatefulWidget {
  const CreateTransactionScreen({super.key});

  @override
  State<CreateTransactionScreen> createState() =>
      _CreateTransactionScreenState();
}

class _CreateTransactionScreenState extends State<CreateTransactionScreen> {
  final TextEditingController _rawContextController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _currencyController = TextEditingController();
  final TextEditingController _itemNameController = TextEditingController();
  final TextEditingController _advancePaidController = TextEditingController();
  final TextEditingController _dueDateController = TextEditingController();
  final TextEditingController _managerPinController = TextEditingController();
  final TextEditingController _customerPinController = TextEditingController();

  bool _isDataLoadedToUi = false;
  DateTime? _selectedDueDate;
  Timer? _debounceTimer;

  void _onExtracted(AIExtracted state) {
    if (!_isDataLoadedToUi) {
      _amountController.text = state.data.totalAmount.toStringAsFixed(2);
      _currencyController.text = state.originalCurrency.toUpperCase();
      _itemNameController.text = state.data.itemName;
      _advancePaidController.text = state.data.advancePaid.toStringAsFixed(2);
      _selectedDueDate = state.data.dueDate != null
          ? DateTime.tryParse(state.data.dueDate!)
          : null;
      _dueDateController.text = _selectedDueDate != null
          ? _formatDueDate(_selectedDueDate!)
          : '';
      _isDataLoadedToUi = true;
    }
  }

  void _scheduleUpdate() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), _dispatchUpdate);
  }

  void _dispatchUpdate() {
    context.read<TransactionBloc>().add(
      UpdatePendingTransactionEvent(
        amount: double.tryParse(_amountController.text),
        currency: _currencyController.text.trim(),
        itemName: _itemNameController.text.trim(),
        advancePaid: double.tryParse(_advancePaidController.text) ?? 0.0,
        dueDate: _selectedDueDate?.toIso8601String(),
      ),
    );
  }

  String _formatDueDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickDueDate(BuildContext context) async {
    final result = await showDatePicker(
      context: context,
      initialDate:
          _selectedDueDate ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (result != null) {
      _selectedDueDate = result;
      _dueDateController.text = _formatDueDate(result);
      _dispatchUpdate();
    }
  }

  @override
  void dispose() {
    _rawContextController.dispose();
    _amountController.dispose();
    _currencyController.dispose();
    _itemNameController.dispose();
    _advancePaidController.dispose();
    _dueDateController.dispose();
    _managerPinController.dispose();
    _customerPinController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignSystem.background,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        title: const Text(
          'New Transaction',
          style: TextStyle(color: DesignSystem.white),
        ),
        elevation: 0,
        leading: const BackButton(color: DesignSystem.white),
      ),
      body: BlocConsumer<TransactionBloc, TransactionState>(
        listener: (context, state) {
          if (state is AIExtracted) {
            debugPrint(
              '[SCREEN] AIExtracted state received, navigating to EditTransactionScreen',
            );
            _onExtracted(state);
            // Navigate to EditTransactionScreen for verification
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    EditTransactionScreen(extractedData: state),
              ),
            );
          } else if (state is TransactionValidated) {
            debugPrint('[SCREEN] TransactionValidated, closing and returning');
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Transaction Secured Locally!')),
            );
            context.read<TransactionBloc>().add(const ResetTransactionEvent());
            Navigator.pop(context);
          } else if (state is TransactionError) {
            debugPrint('[SCREEN] TransactionError: ${state.message}');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.message,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          } else if (state is TransactionInitial) {
            _isDataLoadedToUi = false;
          }
        },
        builder: (context, state) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Raw Context', style: DesignSystem.textTheme.titleLarge),
                const SizedBox(height: 12),
                GlassContainer(
                  child: Column(
                    children: [
                      TextField(
                        controller: _rawContextController,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText:
                              "e.g. Papa Jean 50\$ pour ciment, donné 10\$...",
                          hintStyle: DesignSystem.textTheme.bodyMedium,
                          border: InputBorder.none,
                        ),
                      ),
                      const Divider(height: 32),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DesignSystem.bananaGold,
                          ),
                          onPressed: state is! AIExtracting
                              ? () {
                                  FocusScope.of(context).unfocus();
                                  _isDataLoadedToUi = false;
                                  if (_rawContextController.text.isNotEmpty) {
                                    context.read<TransactionBloc>().add(
                                      ProcessExtractionEvent(
                                        _rawContextController.text,
                                      ),
                                    );
                                  }
                                }
                              : null,
                          icon: const Icon(
                            Icons.auto_awesome,
                            color: DesignSystem.textDark,
                          ),
                          label: Text(
                            state is AIExtracting
                                ? 'Extracting...'
                                : 'Magic Extract',
                            style: DesignSystem.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                if (state is AIExtracting)
                  _buildShimmerEffect()
                else if (state is AIExtracted)
                  _buildReviewSection(state),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildShimmerEffect() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Column(
        children: [
          Container(
            height: 60,
            width: double.infinity,
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 12),
          ),
          Container(height: 60, width: double.infinity, color: Colors.white),
        ],
      ),
    );
  }

  Widget _buildReviewSection(AIExtracted state) {
    final interestRate = state.data.interestRate;
    final hasInterest = interestRate != null && interestRate > 0;
    final canConfirm =
        _managerPinController.text.trim().isNotEmpty &&
        _customerPinController.text.trim().isNotEmpty &&
        state.data.totalAmount > 0 &&
        state.data.advancePaid >= 0 &&
        state.data.balanceDue >= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Review & Edit', style: DesignSystem.textTheme.titleLarge),
        const SizedBox(height: 12),

        GlassContainer(
          child: Column(
            children: [
              TextField(
                controller: _itemNameController,
                decoration: const InputDecoration(labelText: 'Item Name'),
                onChanged: (_) => _scheduleUpdate(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Total Amount',
                      ),
                      onChanged: (_) => _scheduleUpdate(),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _currencyController,
                      decoration: const InputDecoration(labelText: 'Currency'),
                      onChanged: (_) => _scheduleUpdate(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _advancePaidController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Advance Paid',
                      ),
                      onChanged: (_) => _scheduleUpdate(),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _dueDateController,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'Due Date',
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.calendar_today),
                          onPressed: () => _pickDueDate(context),
                        ),
                      ),
                      onTap: () => _pickDueDate(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DesignSystem.emeraldGreen.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Locked Rate:'),
                        Text(
                          '${state.exchangeRateAtTime} CDF/USD',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    if (hasInterest) ...[
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Interest Rate:'),
                          Text(
                            '${(interestRate * 100).toStringAsFixed(1)}%',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Converted Total:',
                          style: TextStyle(
                            color: DesignSystem.emeraldGreen,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '\$${state.convertedAmountUsd.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: DesignSystem.emeraldGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Balance Due:'),
                        Text(
                          '${state.data.balanceDue.toStringAsFixed(2)} ${state.data.currency}',
                          style: const TextStyle(
                            color: DesignSystem.emeraldGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 32),
        Text(
          'Double Validation Signature',
          style: DesignSystem.textTheme.titleLarge,
        ),
        const SizedBox(height: 12),

        GlassContainer(
          child: Column(
            children: [
              TextField(
                controller: _managerPinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Manager PIN',
                  prefixIcon: Icon(
                    Icons.security,
                    color: DesignSystem.emeraldGreen,
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _customerPinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Customer PIN',
                  prefixIcon: Icon(
                    Icons.person,
                    color: DesignSystem.emeraldGreen,
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: canConfirm
                      ? () {
                          FocusScope.of(context).unfocus();
                          context.read<TransactionBloc>().add(
                            ConfirmTransactionEvent(
                              managerPin: _managerPinController.text,
                              customerPin: _customerPinController.text,
                            ),
                          );
                        }
                      : null,
                  child: const Text('Digitally Sign & Save Locally'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
