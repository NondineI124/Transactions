import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../data/services/ai_extraction_service.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/repositories/i_transaction_repository.dart';
import '../../presentation/blocs/transaction_bloc.dart';
import '../../presentation/blocs/transaction_event.dart';

class SynchronizationService {
  final ITransactionRepository _repository;
  final AiExtractionService _aiExtractionService;
  final TransactionBloc _transactionBloc;
  final Connectivity _connectivity;
  StreamSubscription<ConnectivityResult>? _connectivitySubscription;
  StreamSubscription<List<TransactionEntity>>? _pendingTransactionSubscription;
  Timer? _debounceTimer;
  bool _isSyncing = false;

  SynchronizationService({
    required ITransactionRepository repository,
    required AiExtractionService aiExtractionService,
    required TransactionBloc transactionBloc,
    Connectivity? connectivity,
  }) : _repository = repository,
       _aiExtractionService = aiExtractionService,
       _transactionBloc = transactionBloc,
       _connectivity = connectivity ?? Connectivity() {
    _initialize();
  }

  void _initialize() async {
    final currentStatus = await _connectivity.checkConnectivity();
    _onConnectivityChanged(currentStatus);
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _onConnectivityChanged,
    );
    _subscribeToPendingQueue();
  }

  void _onConnectivityChanged(ConnectivityResult status) {
    if (status != ConnectivityResult.none) {
      _scheduleSync();
    }
  }

  void _scheduleSync() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 4), _processPendingQueue);
  }

  void _subscribeToPendingQueue() {
    _pendingTransactionSubscription = _repository.watchTransactions().listen(
      (transactions) {
        final hasPending = transactions.any(
          (transaction) =>
              transaction.syncStatus == SyncStatus.locallyValidated,
        );
        if (hasPending) {
          debugPrint('[SYNC] Local pending transaction detected');
          _scheduleSync();
        }
      },
      onError: (error) {
        debugPrint('[SYNC] Pending queue listener error: $error');
      },
    );
  }

  Future<void> triggerImmediateSync() async {
    debugPrint('[SYNC] Manual sync trigger requested');
    _debounceTimer?.cancel();
    await _processPendingQueue();
  }

  Future<void> _processPendingQueue() async {
    debugPrint('[SYNC] Processing pending queue');
    if (_isSyncing) return;

    final status = await _connectivity.checkConnectivity();
    if (status == ConnectivityResult.none) return;

    _isSyncing = true;
    try {
      final pendingTransactions = await _repository.getPendingSyncQueue();
      if (pendingTransactions.isEmpty) return;

      for (final transaction in pendingTransactions) {
        await _processPendingTransaction(transaction);
      }
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _processPendingTransaction(TransactionEntity transaction) async {
    debugPrint('[SYNC] Processing pending transaction ${transaction.id}');
    try {
      final extraction = await _aiExtractionService.extractTransactionData(
        transaction.rawContext,
      );
      debugPrint('[API] Sending enrichment request for ${transaction.id}');
      final enrichedTransaction = _buildEnrichedEntity(transaction, extraction);
      await _repository.enrichPendingTransaction(
        transactionId: transaction.id,
        updatedTransaction: enrichedTransaction,
      );
    } on AiParsingException catch (e) {
      _transactionBloc.add(SyncFailureEvent(message: e.message));
    } catch (e) {
      debugPrint('[SYNC] Pending transaction processing failed: $e');
      _scheduleSync();
    }
  }

  TransactionEntity _buildEnrichedEntity(
    TransactionEntity transaction,
    StructuredDataDTO extraction,
  ) {
    final keepMonetary = transaction.details is MonetaryDetails;
    final hasItemSignals =
        extraction.quantity != null || (extraction.unit?.isNotEmpty ?? false);

    final TransactionDetails transactionDetails;
    if (keepMonetary) {
      transactionDetails = MonetaryDetails(
        amount: extraction.totalAmount,
        currency: extraction.currency,
      );
    } else if (hasItemSignals && extraction.totalAmount <= 0) {
      transactionDetails = ItemDetails(
        itemName: extraction.itemName,
        quantity: extraction.quantity ?? 1.0,
        unit: extraction.unit ?? 'unit',
      );
    } else {
      transactionDetails = MonetaryDetails(
        amount: extraction.totalAmount,
        currency: extraction.currency,
      );
    }

    return TransactionEntity(
      id: transaction.id,
      syncStatus: SyncStatus.aiEnriched,
      details: transactionDetails,
      rawContext: transaction.rawContext,
      pinHashSignature: transaction.pinHashSignature,
      isSynced: false,
      isPaid: transaction.isPaid,
      advancePaid: extraction.advancePaid,
      balanceDue: extraction.balanceDue,
      createdAt: transaction.createdAt,
    );
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _pendingTransactionSubscription?.cancel();
    _debounceTimer?.cancel();
  }
}
