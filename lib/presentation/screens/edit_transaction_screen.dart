import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/design_system.dart';
import '../blocs/transaction_bloc.dart';
import '../blocs/transaction_event.dart';
import '../blocs/transaction_state.dart';

/// EditTransactionScreen - Review and correct extracted transaction data
/// This screen is shown after successful AI extraction to allow users to verify
/// and make corrections before final confirmation.
class EditTransactionScreen extends StatefulWidget {
  final AIExtracted extractedData;

  const EditTransactionScreen({super.key, required this.extractedData});

  @override
  State<EditTransactionScreen> createState() => _EditTransactionScreenState();
}

class _EditTransactionScreenState extends State<EditTransactionScreen> {
  late TextEditingController _amountController;
  late TextEditingController _currencyController;
  late TextEditingController _itemNameController;
  late TextEditingController _advancePaidController;
  late TextEditingController _dueDateController;
  late TextEditingController _managerPinController;
  late TextEditingController _customerPinController;

  DateTime? _selectedDueDate;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
  }

  void _initializeControllers() {
    _amountController = TextEditingController(
      text: widget.extractedData.data.totalAmount.toStringAsFixed(2),
    );
    _currencyController = TextEditingController(
      text: widget.extractedData.data.currency.toUpperCase(),
    );
    _itemNameController = TextEditingController(
      text: widget.extractedData.data.itemName,
    );
    _advancePaidController = TextEditingController(
      text: widget.extractedData.data.advancePaid.toStringAsFixed(2),
    );
    _selectedDueDate = widget.extractedData.data.dueDate != null
        ? DateTime.tryParse(widget.extractedData.data.dueDate!)
        : null;
    _dueDateController = TextEditingController(
      text: _selectedDueDate != null ? _formatDueDate(_selectedDueDate!) : '',
    );
    _managerPinController = TextEditingController();
    _customerPinController = TextEditingController();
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
    final interestRate = widget.extractedData.data.interestRate;
    final hasInterest = interestRate != null && interestRate > 0;
    final canConfirm =
        _managerPinController.text.trim().isNotEmpty &&
        _customerPinController.text.trim().isNotEmpty &&
        widget.extractedData.data.totalAmount > 0 &&
        widget.extractedData.data.advancePaid >= 0 &&
        widget.extractedData.data.balanceDue >= 0;

    return Scaffold(
      backgroundColor: DesignSystem.background,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        title: const Text(
          'Verify Extracted Data',
          style: TextStyle(color: DesignSystem.white),
        ),
        elevation: 0,
        leading: BackButton(
          color: DesignSystem.white,
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: BlocConsumer<TransactionBloc, TransactionState>(
        listener: (context, state) {
          if (state is TransactionValidated) {
            debugPrint(
              '[SCREEN] Transaction validated, returning to previous screen',
            );
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Transaction Secured Locally!'),
                backgroundColor: DesignSystem.emeraldGreen,
              ),
            );
            Navigator.pop(context);
          } else if (state is TransactionError) {
            debugPrint('[SCREEN] Transaction error: ${state.message}');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        builder: (context, state) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Review & Correct',
                  style: DesignSystem.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),

                // Data Entry Section
                GlassContainer(
                  child: Column(
                    children: [
                      TextField(
                        controller: _itemNameController,
                        decoration: const InputDecoration(
                          labelText: 'Item Name',
                          prefixIcon: Icon(Icons.shopping_bag),
                        ),
                        onChanged: (_) => _scheduleUpdate(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _amountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Total Amount',
                                prefixIcon: Icon(Icons.attach_money),
                              ),
                              onChanged: (_) => _scheduleUpdate(),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 1,
                            child: TextField(
                              controller: _currencyController,
                              decoration: const InputDecoration(
                                labelText: 'Currency',
                                prefixIcon: Icon(Icons.currency_exchange),
                              ),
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
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Advance Paid',
                                prefixIcon: Icon(Icons.payments),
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
                                prefixIcon: const Icon(Icons.calendar_today),
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.edit),
                                  onPressed: () => _pickDueDate(context),
                                ),
                              ),
                              onTap: () => _pickDueDate(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Summary Section
                Text(
                  'Transaction Summary',
                  style: DesignSystem.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),

                GlassContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSummaryRow(
                        'Locked Exchange Rate:',
                        '${widget.extractedData.exchangeRateAtTime} CDF/USD',
                        isHighlight: true,
                      ),
                      if (hasInterest) ...[
                        const Divider(height: 20),
                        _buildSummaryRow(
                          'Interest Rate:',
                          '${(interestRate * 100).toStringAsFixed(1)}%',
                        ),
                      ],
                      const Divider(height: 20),
                      _buildSummaryRow(
                        'Converted Total (USD):',
                        '\$${widget.extractedData.convertedAmountUsd.toStringAsFixed(2)}',
                        isHighlight: true,
                      ),
                      const Divider(height: 20),
                      _buildSummaryRow(
                        'Balance Due:',
                        '${widget.extractedData.data.balanceDue.toStringAsFixed(2)} ${widget.extractedData.data.currency}',
                        isHighlight: true,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // PIN Validation Section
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
                        maxLength: 4,
                        decoration: const InputDecoration(
                          labelText: 'Manager PIN (4 digits)',
                          prefixIcon: Icon(Icons.verified_user),
                          counterText: '',
                        ),
                        onChanged: (_) {
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _customerPinController,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        decoration: const InputDecoration(
                          labelText: 'Customer PIN (4 digits)',
                          prefixIcon: Icon(Icons.person_pin),
                          counterText: '',
                        ),
                        onChanged: (_) {
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                        label: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: canConfirm
                              ? DesignSystem.emeraldGreen
                              : Colors.grey,
                        ),
                        onPressed: canConfirm
                            ? () {
                                debugPrint(
                                  '[SCREEN] Confirming transaction with manager PIN: '
                                  '${_managerPinController.text}, '
                                  'customer PIN: ${_customerPinController.text}',
                                );
                                context.read<TransactionBloc>().add(
                                  ConfirmTransactionEvent(
                                    managerPin: _managerPinController.text,
                                    customerPin: _customerPinController.text,
                                  ),
                                );
                              }
                            : null,
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Confirm Transaction'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummaryRow(
    String label,
    String value, {
    bool isHighlight = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: isHighlight
                ? DesignSystem.emeraldGreen
                : DesignSystem.textDark,
            fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isHighlight ? 16 : 14,
            color: isHighlight
                ? DesignSystem.emeraldGreen
                : DesignSystem.textDark,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
