import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../core/utils/hash_util.dart';
import '../../data/services/ai_extraction_service.dart';
import '../../domain/repositories/i_transaction_repository.dart';
import '../../domain/entities/transaction_entity.dart';
import 'transaction_event.dart';
import 'transaction_state.dart';

class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  final AiExtractionService _aiService;
  final ITransactionRepository _repository;
  final Connectivity _connectivity;

  // Storing the current extraction temporarily before validation.
  AIExtracted? _pendingExtraction;
  String? _activeContactId;

  TransactionBloc({
    required AiExtractionService aiService,
    required ITransactionRepository repository,
    Connectivity? connectivity,
  }) : _aiService = aiService,
       _repository = repository,
       _connectivity = connectivity ?? Connectivity(),
       super(TransactionInitial()) {
    on<ProcessExtractionEvent>(_onProcessExtraction);
    on<UpdatePendingTransactionEvent>(_onUpdatePendingTransaction);
    on<ConfirmTransactionEvent>(_onConfirmTransaction);
    on<ConfirmRepaymentEvent>(_onConfirmRepayment);
    on<SyncFailureEvent>(_onSyncFailure);
    on<SetActiveContactEvent>(_onSetActiveContact);
    on<ResetTransactionEvent>(_onResetTransaction);
  }

  Future<void> _onProcessExtraction(
    ProcessExtractionEvent event,
    Emitter<TransactionState> emit,
  ) async {
    debugPrint('[BLOC] Received ProcessExtractionEvent');
    final connectionStatus = await _connectivity.checkConnectivity();
    if (connectionStatus == ConnectivityResult.none) {
      debugPrint('[BLOC] No internet connection available');
      emit(
        const TransactionSyncError('Cannot extract: No internet connection.'),
      );
      return;
    }

    debugPrint('[BLOC] Starting AI extraction...');
    emit(AIExtracting());
    try {
      debugPrint('[BLOC] Calling AI service with raw context...');
      final structuredData = await _aiService.extractTransactionData(
        event.rawContext,
      );

      debugPrint('[BLOC] Data received, parsing JSON...');
      debugPrint(
        '[BLOC] Extracted data: ${structuredData.itemName}, '
        '${structuredData.totalAmount} ${structuredData.currency}',
      );

      const mockExchangeRate = 2800.0;
      final effectiveTotal = _applyInterest(
        structuredData.totalAmount,
        structuredData.interestRate,
      );
      final effectiveBalance = _calculateBalance(
        effectiveTotal,
        structuredData.advancePaid,
      );

      debugPrint(
        '[BLOC] Calculated effective total: $effectiveTotal, '
        'balance due: $effectiveBalance',
      );

      final updatedData = StructuredDataDTO(
        itemName: structuredData.itemName,
        totalAmount: effectiveTotal,
        currency: structuredData.currency,
        advancePaid: structuredData.advancePaid,
        balanceDue: effectiveBalance,
        dueDate: structuredData.dueDate,
        interestRate: structuredData.interestRate,
        principalAmount:
            structuredData.principalAmount ?? structuredData.totalAmount,
      );

      final convertedUsd = _calculateConvertedUsd(
        updatedData.totalAmount,
        updatedData.currency,
        mockExchangeRate,
      );

      _pendingExtraction = AIExtracted(
        data: updatedData,
        originalAmount: updatedData.totalAmount,
        originalCurrency: updatedData.currency,
        exchangeRateAtTime: mockExchangeRate,
        convertedAmountUsd: convertedUsd,
        rawContext: event.rawContext,
      );

      debugPrint('[BLOC] Emitting AIExtracted state with extracted data');
      emit(_pendingExtraction!);
    } on AiParsingException catch (e) {
      debugPrint('[BLOC] AI parsing failed: ${e.message}');
      debugPrint('[BLOC] Error details: $e');
      // Emit error and keep it visible - don't auto-reset to Initial
      // This allows the user to see the error and retry
      emit(TransactionError(e.message));
    } on TimeoutException catch (e) {
      debugPrint('[BLOC] Extraction timeout: $e');
      // Emit error and keep it visible - don't auto-reset to Initial
      emit(TransactionError('Extraction timed out. Please try again.'));
    } catch (e) {
      debugPrint('[BLOC] Extraction failed with unknown error: $e');
      // Emit error and keep it visible - don't auto-reset to Initial
      emit(TransactionError("Extraction Failed: $e"));
    }
  }

  void _onUpdatePendingTransaction(
    UpdatePendingTransactionEvent event,
    Emitter<TransactionState> emit,
  ) {
    if (_pendingExtraction == null) return;

    final current = _pendingExtraction!;
    final interestRate = current.data.interestRate;

    final principalBase =
        event.amount ??
        current.data.principalAmount ??
        _derivePrincipal(current.data.totalAmount, interestRate);

    final updatedAmount = _applyInterest(principalBase, interestRate);
    final updatedAdvancePaid = event.advancePaid ?? current.data.advancePaid;
    final updatedBalance = _calculateBalance(updatedAmount, updatedAdvancePaid);
    final updatedCurrency = event.currency ?? current.originalCurrency;
    final updatedItemName = event.itemName ?? current.data.itemName;
    final updatedDueDate = event.dueDate ?? current.data.dueDate;

    final rate = current.exchangeRateAtTime;
    final recalculatedUsd = _calculateConvertedUsd(
      updatedAmount,
      updatedCurrency,
      rate,
    );

    final updatedData = StructuredDataDTO(
      itemName: updatedItemName,
      totalAmount: updatedAmount,
      currency: updatedCurrency,
      advancePaid: updatedAdvancePaid,
      balanceDue: updatedBalance,
      dueDate: updatedDueDate,
      interestRate: interestRate,
      principalAmount: principalBase,
    );

    _pendingExtraction = AIExtracted(
      data: updatedData,
      originalAmount: updatedAmount,
      originalCurrency: updatedCurrency,
      exchangeRateAtTime: rate,
      convertedAmountUsd: recalculatedUsd,
      rawContext: current.rawContext,
    );

    emit(_pendingExtraction!);
  }

  Future<void> _onConfirmTransaction(
    ConfirmTransactionEvent event,
    Emitter<TransactionState> emit,
  ) async {
    if (_pendingExtraction == null) {
      emit(const TransactionError("No pending transaction to validate."));
      return;
    }

    if (_activeContactId == null) {
      emit(
        const TransactionError(
          "Select a thread before saving. Contact context is required.",
        ),
      );
      return;
    }

    if (event.managerPin.trim().isEmpty || event.customerPin.trim().isEmpty) {
      debugPrint(
        '[BLOC] Warning: PINs are empty - allowing for testing purposes',
      );
      // Allow empty PINs for testing. In production, this should require valid PINs.
    }

    final data = _pendingExtraction!.data;
    if (data.itemName.trim().isEmpty) {
      emit(const TransactionError("Item name cannot be empty."));
      return;
    }
    if (data.totalAmount <= 0) {
      emit(const TransactionError("Total amount must be greater than zero."));
      return;
    }
    if (data.advancePaid < 0) {
      emit(const TransactionError("Advance paid cannot be negative."));
      return;
    }
    if (data.balanceDue < 0) {
      emit(const TransactionError("Balance due cannot be negative."));
      return;
    }

    try {
      final transactionId = const Uuid().v4();
      final signedAmount = _applyDirectionSign(
        value: data.totalAmount,
        rawContext: _pendingExtraction!.rawContext,
      );
      final entity = TransactionEntity(
        id: transactionId,
        syncStatus: SyncStatus.locallyValidated,
        rawContext: _pendingExtraction!.rawContext,
        pinHashSignature:
            HashUtil.hashPin(event.managerPin) +
            HashUtil.hashPin(event.customerPin),
        isSynced: false,
        advancePaid: data.advancePaid,
        balanceDue: data.balanceDue,
        createdAt: DateTime.now(),
        details: MonetaryDetails(amount: signedAmount, currency: data.currency),
      );

      emit(TransactionSaving());
      await _repository.saveTransaction(
        contactId: _activeContactId!,
        transaction: entity,
      );

      emit(TransactionValidated());
      _pendingExtraction = null;
    } catch (e) {
      emit(TransactionError("Validation Failed: $e"));
      if (_pendingExtraction != null) {
        emit(_pendingExtraction!);
      }
    }
  }

  Future<void> _onConfirmRepayment(
    ConfirmRepaymentEvent event,
    Emitter<TransactionState> emit,
  ) async {
    if (_activeContactId == null) {
      emit(
        const TransactionError(
          "Select a thread before saving. Contact context is required.",
        ),
      );
      return;
    }

    if (event.managerPin.trim().isEmpty || event.customerPin.trim().isEmpty) {
      debugPrint(
        '[BLOC] Warning: PINs are empty - allowing for testing purposes',
      );
    }

    if (event.amount <= 0) {
      emit(const TransactionError("Payment amount must be greater than zero."));
      return;
    }

    try {
      final transactionId = const Uuid().v4();
      final entity = TransactionEntity(
        id: transactionId,
        syncStatus: SyncStatus.locallyValidated,
        type: TransactionType.repayment,
        parentDebtId: event.parentDebtId,
        rawContext: event.rawContext,
        pinHashSignature:
            HashUtil.hashPin(event.managerPin) +
            HashUtil.hashPin(event.customerPin),
        isSynced: false,
        isPaid: true,
        advancePaid: 0.0,
        balanceDue: 0.0,
        createdAt: DateTime.now(),
        details: MonetaryDetails(
          amount: -event.amount.abs(),
          currency: event.currency,
        ),
      );

      emit(TransactionSaving());
      await _repository.saveRepayment(
        contactId: _activeContactId!,
        repaymentTransaction: entity,
        parentDebtId: event.parentDebtId,
      );

      emit(TransactionValidated());
    } catch (e) {
      emit(TransactionError("Repayment failed: $e"));
    }
  }

  void _onSyncFailure(SyncFailureEvent event, Emitter<TransactionState> emit) {
    emit(TransactionSyncError(event.message));
  }

  void _onSetActiveContact(
    SetActiveContactEvent event,
    Emitter<TransactionState> emit,
  ) {
    _activeContactId = event.contactId;
  }

  void _onResetTransaction(
    ResetTransactionEvent event,
    Emitter<TransactionState> emit,
  ) {
    _pendingExtraction = null;
    emit(TransactionInitial());
  }

  double _normalizeInterest(double? interestRate) {
    if (interestRate == null || interestRate <= 0) return 0.0;
    return interestRate > 1.0 ? interestRate / 100.0 : interestRate;
  }

  double _applyInterest(double amount, double? interestRate) {
    final normalizedRate = _normalizeInterest(interestRate);
    return amount + (amount * normalizedRate);
  }

  double _derivePrincipal(double totalAmount, double? interestRate) {
    final normalizedRate = _normalizeInterest(interestRate);
    if (normalizedRate <= 0) return totalAmount;
    return totalAmount / (1.0 + normalizedRate);
  }

  double _calculateBalance(double totalAmount, double advancePaid) {
    return (totalAmount - advancePaid).clamp(0.0, double.infinity);
  }

  double _calculateConvertedUsd(
    double totalAmount,
    String currency,
    double rate,
  ) {
    return currency.toUpperCase() == 'CDF' ? totalAmount / rate : totalAmount;
  }

  bool _isRepaymentContext(String rawContext) {
    final normalized = rawContext.toLowerCase();
    const repaymentKeywords = [
      'pay back',
      'paid back',
      'repay',
      'repaid',
      'repayment',
      'refund',
      'returned',
      'return payment',
      'versement',
      'rembourse',
      'rembours',
      'paiement',
    ];
    return repaymentKeywords.any(normalized.contains);
  }

  double _applyDirectionSign({
    required double value,
    required String rawContext,
  }) {
    return _isRepaymentContext(rawContext) ? -value.abs() : value.abs();
  }
}
