import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:transactions/data/models/contact_model.dart';
import 'package:transactions/domain/repositories/i_transaction_repository.dart';
import 'package:transactions/presentation/blocs/shop_management_bloc.dart';
import 'package:transactions/presentation/blocs/shop_management_event.dart';
import 'package:transactions/presentation/screens/main_navigation_screen.dart';

import 'core/config/env_config.dart';
import 'core/theme/design_system.dart';
import 'data/models/admin_user_model.dart';
import 'data/models/shop_model.dart';
import 'data/models/transaction_model.dart';
import 'data/repositories/isar_shop_repository.dart';
import 'data/repositories/isar_transaction_repository.dart';
import 'data/services/ai_extraction_service.dart';
import 'data/services/synchronization_service.dart';
import 'presentation/blocs/transaction_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Load DotEnv secure configuration
  await EnvConfig.load();

  // 2. Initialize strictly normalized Isar native structures
  final dir = await getApplicationDocumentsDirectory();
  final isar = await Isar.open(
    [
      TransactionModelSchema,
      ShopModelSchema,
      AdminUserModelSchema,
      ContactModelSchema,
      // SyncQueueItemModelSchema,
    ],
    directory: dir.path,
    inspector: false,
  );

  // 3. Declare native Repository injections
  final transactionRepository = IsarTransactionRepository(isar);
  final shopRepository = IsarShopRepository(isar);
  final aiExtractionService = AiExtractionService();
  final transactionBloc = TransactionBloc(
    aiService: aiExtractionService,
    repository: transactionRepository,
  );
  final synchronizationService = SynchronizationService(
    repository: transactionRepository,
    aiExtractionService: aiExtractionService,
    transactionBloc: transactionBloc,
  );

  runApp(
    MyApp(
      transactionRepository: transactionRepository,
      shopRepository: shopRepository,
      aiExtractionService: aiExtractionService,
      transactionBloc: transactionBloc,
      synchronizationService: synchronizationService,
    ),
  );
}

class MyApp extends StatelessWidget {
  final IsarTransactionRepository transactionRepository;
  final IsarShopRepository shopRepository;
  final AiExtractionService aiExtractionService;
  final TransactionBloc transactionBloc;
  final SynchronizationService synchronizationService;

  const MyApp({
    super.key,
    required this.transactionRepository,
    required this.shopRepository,
    required this.aiExtractionService,
    required this.transactionBloc,
    required this.synchronizationService,
  });

  @override
  Widget build(BuildContext context) {
    synchronizationService;
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ITransactionRepository>.value(
          value: transactionRepository,
        ),
        RepositoryProvider<IsarTransactionRepository>.value(
          value: transactionRepository,
        ),
        RepositoryProvider<AiExtractionService>.value(
          value: aiExtractionService,
        ),
        RepositoryProvider<SynchronizationService>.value(
          value: synchronizationService,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: transactionBloc),
          BlocProvider(
            create: (context) =>
                ShopManagementBloc(repository: shopRepository)
                  ..add(const LoadInitialShopEvent()),
          ),
        ],
        child: MaterialApp(
          title: 'Keba Trust',
          theme: DesignSystem.themeData,
          home: const MainNavigationScreen(),
        ),
      ),
    );
  }
}
