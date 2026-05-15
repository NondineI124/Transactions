import '../../domain/entities/contact_entity.dart';
import '../../domain/entities/transaction_entity.dart';

abstract class ITransactionRepository {
  Stream<List<ContactEntity>> watchAllThreads();

  Stream<List<TransactionEntity>> watchTransactions();

  Future<ContactEntity> createContact({
    required String name,
    String phoneNumber,
  });

  Stream<ContactEntity?> watchContactThread(String contactId);

  Future<void> saveTransaction({
    required String contactId,
    required TransactionEntity transaction,
  });

  Future<void> saveRepayment({
    required String contactId,
    required TransactionEntity repaymentTransaction,
    required String parentDebtId,
  });

  Future<void> enrichPendingTransaction({
    required String transactionId,
    required TransactionEntity updatedTransaction,
  });

  Future<void> saveValidatedDraft({
    required String contactId,
    required String managerPin,
    required String customerPin,
    required String rawIntent,
  });

  Future<List<TransactionEntity>> getPendingSyncQueue();
}
