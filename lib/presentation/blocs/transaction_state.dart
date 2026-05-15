import 'package:equatable/equatable.dart';
import '../../data/services/ai_extraction_service.dart';

abstract class TransactionState extends Equatable {
  const TransactionState();

  @override
  List<Object?> get props => [];
}

class TransactionInitial extends TransactionState {}

class AIExtracting extends TransactionState {}

class AIExtracted extends TransactionState {
  final StructuredDataDTO data;
  final double originalAmount;
  final String originalCurrency;
  final double exchangeRateAtTime;
  final double convertedAmountUsd;
  final String rawContext;

  const AIExtracted({
    required this.data,
    required this.originalAmount,
    required this.originalCurrency,
    required this.exchangeRateAtTime,
    required this.convertedAmountUsd,
    required this.rawContext,
  });

  @override
  List<Object?> get props => [
    data,
    originalAmount,
    originalCurrency,
    exchangeRateAtTime,
    convertedAmountUsd,
    rawContext,
  ];
}

class TransactionValidated extends TransactionState {}

class TransactionSaving extends TransactionState {}

class TransactionSyncError extends TransactionState {
  final String message;
  const TransactionSyncError(this.message);

  @override
  List<Object?> get props => [message];
}

class TransactionError extends TransactionState {
  final String message;
  const TransactionError(this.message);

  @override
  List<Object?> get props => [message];
}
