import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/design_system.dart';
import '../../data/services/ai_extraction_service.dart';
import '../blocs/transaction_bloc.dart';
import '../blocs/transaction_event.dart';
import '../blocs/transaction_state.dart';

/// TransactionForm - A form for manual transaction entry with AI extraction integration
///
/// This form captures transaction details and integrates with the TransactionBloc
/// to populate fields from AI-extracted data. The user must still click Save to
/// commit the transaction.
///
/// [initialText] - If provided, will be auto-filled into the raw context field
/// and extraction will be triggered immediately.
/// [parentDebtId] - If provided, this form is for creating a REPAYMENT transaction
/// (payment toward an existing debt). The UI will adapt to show payment amount only.
class TransactionForm extends StatefulWidget {
  final String? contactId;
  final String? initialText;
  final String? parentDebtId;

  const TransactionForm({
    super.key,
    this.contactId,
    this.initialText,
    this.parentDebtId,
  });

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  // Form controllers
  late TextEditingController _itemNameController;
  late TextEditingController _amountController;
  late TextEditingController _quantityController;
  late TextEditingController _unitController;
  late TextEditingController _advancePaidController;
  late TextEditingController _balanceDueController;
  late TextEditingController _rawContextController;

  // Local state
  String _selectedCurrency = 'CDF';
  String? _errorMessage;
  bool _isExtracting = false;

  @override
  void initState() {
    super.initState();
    _initializeControllers();

    // If initialText is provided, fill it and trigger extraction immediately
    if (widget.initialText != null && widget.initialText!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        debugPrint('[FORM] InitialText provided: ${widget.initialText}');
        _rawContextController.text = widget.initialText!;

        // Trigger extraction automatically
        Future.delayed(const Duration(milliseconds: 100), () {
          if (!mounted) return;
          debugPrint('[FORM] Auto-triggering extraction with initialText');
          context.read<TransactionBloc>().add(
            ProcessExtractionEvent(widget.initialText!),
          );
        });
      });
    }
  }

  void _initializeControllers() {
    _itemNameController = TextEditingController();
    _amountController = TextEditingController();
    _quantityController = TextEditingController();
    _unitController = TextEditingController();
    _advancePaidController = TextEditingController();
    _balanceDueController = TextEditingController();
    _rawContextController = TextEditingController();
  }

  /// Maps StructuredDataDTO to form controllers
  /// Handles null safety for optional fields (quantity, unit)
  // void _populateFormFromExtraction(StructuredDataDTO data) {
  //   debugPrint('[FORM] Populating form with QWEN data: ${data.itemName}');

  //   // On utilise Future.microtask pour s'assurer que le clavier ou d'autres
  //   // micro-interactions n'interfèrent pas avec le remplissage des champs
  //   Future.microtask(() {
  //     if (!mounted) return;

  //     setState(() {
  //       // Nettoyage des données avant affichage
  //       _isExtracting = false;
  //       _errorMessage = null;

  //       // Assignation directe aux contrôleurs
  //       _itemNameController.text = data.itemName;

  //       // On évite les .00 inutiles pour les montants ronds (plus propre pour Keba)
  //       _amountController.text = data.totalAmount % 1 == 0
  //           ? data.totalAmount.toInt().toString()
  //           : data.totalAmount.toStringAsFixed(2);

  //       _advancePaidController.text = data.advancePaid % 1 == 0
  //           ? data.advancePaid.toInt().toString()
  //           : data.advancePaid.toStringAsFixed(2);

  //       _balanceDueController.text = data.balanceDue % 1 == 0
  //           ? data.balanceDue.toInt().toString()
  //           : data.balanceDue.toStringAsFixed(2);

  //       _quantityController.text = data.quantity?.toString() ?? '';
  //       _unitController.text = data.unit ?? '';

  //       // Mise à jour de la devise (Dropdown)
  //       _selectedCurrency = data.currency.toUpperCase();
  //     });

  //     debugPrint('[FORM] UI Redraw triggered for ${data.itemName}');
  //   });
  // }

  void _populateFormFromExtraction(StructuredDataDTO data) {
    debugPrint('[FORM] Populating form with data: ${data.itemName}');

    if (!mounted) return;

    // CRITICAL: Update all TextEditingController values BEFORE calling setState
    // This ensures all controllers are synchronized before the rebuild
    _itemNameController.text = data.itemName;
    _amountController.text = data.totalAmount % 1 == 0
        ? data.totalAmount.toInt().toString()
        : data.totalAmount.toStringAsFixed(2);
    _advancePaidController.text = data.advancePaid % 1 == 0
        ? data.advancePaid.toInt().toString()
        : data.advancePaid.toStringAsFixed(2);
    _balanceDueController.text = data.balanceDue % 1 == 0
        ? data.balanceDue.toInt().toString()
        : data.balanceDue.toStringAsFixed(2);
    _quantityController.text = data.quantity?.toString() ?? '';
    _unitController.text = data.unit ?? '';

    // CRITICAL: Call setState AFTER all controller updates to trigger UI rebuild
    setState(() {
      _isExtracting = false;
      _errorMessage = null;
      _selectedCurrency = data.currency.toUpperCase();
    });

    debugPrint(
      '[FORM] Form population complete - quantity: ${data.quantity}, unit: ${data.unit}',
    );
  }

  /// Clears all form fields and resets state
  void _clearForm() {
    _itemNameController.clear();
    _amountController.clear();
    _quantityController.clear();
    _unitController.clear();
    _advancePaidController.clear();
    _balanceDueController.clear();
    _rawContextController.clear();

    setState(() {
      _selectedCurrency = 'CDF';
      _errorMessage = null;
      _isExtracting = false;
    });
  }

  /// Validates form data before saving
  bool _validateForm() {
    if (widget.parentDebtId == null) {
      // For regular debts, validate all fields
      if (_itemNameController.text.isEmpty) {
        setState(() => _errorMessage = 'Item name is required');
        return false;
      }
    }

    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _errorMessage = 'Amount must be a positive number');
      return false;
    }

    if (widget.parentDebtId == null) {
      // For regular debts, validate advance paid
      final advancePaid = double.tryParse(_advancePaidController.text) ?? 0.0;
      if (advancePaid < 0) {
        setState(() => _errorMessage = 'Advance paid cannot be negative');
        return false;
      }
    }

    return true;
  }

  /// Saves the transaction by emitting the proper confirmation event.
  void _saveTransaction() {
    if (!_validateForm()) return;

    final amount = double.tryParse(_amountController.text) ?? 0.0;
    debugPrint('[FORM] Saving transaction amount: $amount');

    if (widget.parentDebtId != null) {
      context.read<TransactionBloc>().add(
        ConfirmRepaymentEvent(
          managerPin: '',
          customerPin: '',
          parentDebtId: widget.parentDebtId!,
          rawContext: _rawContextController.text.trim(),
          currency: _selectedCurrency,
          amount: amount,
        ),
      );
    } else {
      // For testing, emit ConfirmTransactionEvent with empty PINs
      // In production, this should require valid manager/customer PIN codes
      context.read<TransactionBloc>().add(
        const ConfirmTransactionEvent(managerPin: '', customerPin: ''),
      );
    }

    // Note: Modal will be closed automatically when TransactionValidated state is received
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _amountController.dispose();
    _quantityController.dispose();
    _unitController.dispose();
    _advancePaidController.dispose();
    _balanceDueController.dispose();
    _rawContextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignSystem.background,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        title: Text(
          widget.parentDebtId != null ? 'Record Payment' : 'New Transaction',
          style: const TextStyle(color: DesignSystem.white),
        ),
        elevation: 0,
      ),
      body: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: BlocListener<TransactionBloc, TransactionState>(
          // ═══════════════════════════════════════════════════════════════
          // BLOCK LISTENER - Handles AI extraction results
          // ═══════════════════════════════════════════════════════════════
          listener: (context, state) {
            debugPrint(
              '[FORM] BlocListener received state: ${state.runtimeType}',
            );

            // Handle extraction loading state
            if (state is AIExtracting) {
              debugPrint('[FORM] Extraction in progress...');
              setState(() {
                _isExtracting = true;
                _errorMessage = null;
              });
            }
            // Handle successful extraction
            else if (state is AIExtracted) {
              debugPrint(
                '[FORM] Successfully extracted: ${state.data.itemName}',
              );
              _populateFormFromExtraction(state.data);
            }
            // Handle extraction errors
            else if (state is TransactionError) {
              debugPrint('[FORM] Extraction error: ${state.message}');
              setState(() {
                _isExtracting = false;
                _errorMessage = state.message;
              });

              // Show error snackbar
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Error: ${state.message}',
                    style: const TextStyle(color: DesignSystem.white),
                  ),
                  backgroundColor: Colors.red,
                  duration: const Duration(seconds: 4),
                  action: SnackBarAction(
                    label: 'Dismiss',
                    textColor: DesignSystem.white,
                    onPressed: () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    },
                  ),
                ),
              );
            }
            // Handle initial state (form reset)
            else if (state is TransactionInitial) {
              debugPrint('[FORM] TransactionInitial received, clearing form');
              _clearForm();
            }
            // Handle successful transaction save
            else if (state is TransactionValidated) {
              debugPrint('[FORM] Transaction validated and saved successfully');
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Transaction saved successfully!'),
                  backgroundColor: DesignSystem.emeraldGreen,
                  duration: Duration(seconds: 2),
                ),
              );
              if (mounted) {
                Navigator.of(context).pop();
              }
            }
          },
          // ═══════════════════════════════════════════════════════════════
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ═══════════════════════════════════════════════════════════════
                // RAW CONTEXT INPUT & EXTRACT BUTTON
                // ═══════════════════════════════════════════════════════════════
                // For repayments, show simplified input
                Text(
                  widget.parentDebtId != null
                      ? 'Payment Details'
                      : 'AI Extraction',
                  style: DesignSystem.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                GlassContainer(
                  child: Column(
                    children: [
                      TextField(
                        controller: _rawContextController,
                        maxLines: 3,
                        enabled: !_isExtracting,
                        decoration: InputDecoration(
                          hintText: widget.parentDebtId != null
                              ? 'e.g., Paid in cash, partial payment...'
                              : 'e.g., Papa Jean gave 50\$ for cement, paid 10\$...',
                          hintStyle: DesignSystem.textTheme.bodyMedium,
                          labelText: widget.parentDebtId != null
                              ? 'Payment notes (optional)'
                              : 'Describe the transaction',
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                      ),
                      // Only show Extract button for regular debts, not for repayments
                      if (widget.parentDebtId == null) ...[
                        const Divider(height: 32),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: DesignSystem.bananaGold,
                              disabledBackgroundColor: Colors.grey[300],
                            ),
                            onPressed:
                                !_isExtracting &&
                                    _rawContextController.text.isNotEmpty
                                ? () {
                                    FocusScope.of(context).unfocus();
                                    debugPrint(
                                      '[FORM] Triggering extraction with: ${_rawContextController.text}',
                                    );
                                    context.read<TransactionBloc>().add(
                                      ProcessExtractionEvent(
                                        _rawContextController.text,
                                      ),
                                    );
                                  }
                                : null,
                            icon: Icon(
                              _isExtracting
                                  ? Icons.hourglass_bottom
                                  : Icons.auto_awesome,
                              color: _isExtracting
                                  ? Colors.grey
                                  : DesignSystem.textDark,
                            ),
                            label: Text(
                              _isExtracting ? 'Extracting...' : 'Magic Extract',
                              style: DesignSystem.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: _isExtracting
                                    ? Colors.grey
                                    : DesignSystem.textDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // ═══════════════════════════════════════════════════════════════
                // TRANSACTION DETAILS
                // ═══════════════════════════════════════════════════════════════
                Text(
                  widget.parentDebtId != null
                      ? 'Payment Amount'
                      : 'Transaction Details',
                  style: DesignSystem.textTheme.titleLarge,
                ),
                const SizedBox(height: 20),

                // Error message display (if any)
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red, width: 1),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.red, fontSize: 14),
                    ),
                  ),

                // Progress indicator during extraction
                if (_isExtracting) ...[
                  const LinearProgressIndicator(
                    backgroundColor: Color(0xFFE8E8E8),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      DesignSystem.emeraldGreen,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Extracting data from AI...',
                    style: TextStyle(
                      fontSize: 12,
                      color: DesignSystem.textLight,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Form fields in GlassContainer
                GlassContainer(
                  child: Column(
                    children: [
                      // Item Name - Hidden for repayments
                      if (widget.parentDebtId == null)
                        TextField(
                          controller: _itemNameController,
                          enabled: !_isExtracting,
                          decoration: const InputDecoration(
                            labelText: 'Item Name',
                            prefixIcon: Icon(Icons.shopping_bag),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                        ),
                      if (widget.parentDebtId == null)
                        const SizedBox(height: 16),

                      // Amount & Currency Row
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _amountController,
                              enabled: !_isExtracting,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Amount',
                                prefixIcon: Icon(Icons.attach_money),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 1,
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(_selectedCurrency),
                              initialValue: _selectedCurrency,
                              isExpanded: true,
                              onChanged: _isExtracting
                                  ? null
                                  : (String? newValue) {
                                      if (newValue != null) {
                                        setState(
                                          () => _selectedCurrency = newValue,
                                        );
                                      }
                                    },
                              items: const [
                                DropdownMenuItem(
                                  value: 'CDF',
                                  child: Text('CDF'),
                                ),
                                DropdownMenuItem(
                                  value: 'USD',
                                  child: Text('USD'),
                                ),
                                DropdownMenuItem(
                                  value: 'EUR',
                                  child: Text('EUR'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Currency',
                                prefixIcon: Icon(Icons.currency_exchange),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Quantity & Unit Row (nullable fields) - Hidden for repayments
                      if (widget.parentDebtId == null)
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _quantityController,
                                enabled: !_isExtracting,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Quantity (optional)',
                                  prefixIcon: Icon(Icons.numbers),
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _unitController,
                                enabled: !_isExtracting,
                                decoration: const InputDecoration(
                                  labelText: 'Unit (optional)',
                                  prefixIcon: Icon(Icons.straighten),
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (widget.parentDebtId == null)
                        const SizedBox(height: 16),

                      // Advance Paid & Balance Due Row - Hidden for repayments
                      if (widget.parentDebtId == null)
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _advancePaidController,
                                enabled: !_isExtracting,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Advance Paid',
                                  prefixIcon: Icon(Icons.payments),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _balanceDueController,
                                enabled: false, // Read-only (auto-calculated)
                                decoration: const InputDecoration(
                                  labelText: 'Balance Due',
                                  prefixIcon: Icon(Icons.trending_up),
                                  hintText: 'Auto-calculated',
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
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
                        onPressed: !_isExtracting ? _clearForm : null,
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: !_isExtracting ? _saveTransaction : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: !_isExtracting
                              ? DesignSystem.emeraldGreen
                              : Colors.grey,
                        ),
                        icon: const Icon(Icons.save),
                        label: Text(
                          widget.parentDebtId != null
                              ? 'Save Payment'
                              : 'Save Transaction',
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
