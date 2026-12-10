import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'config/routes.dart';
import 'config/theme.dart';
import 'core/database/database_service.dart';
import 'core/firebase/firebase_service.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/groups/data/contact_repository.dart';
import 'features/groups/data/group_repository.dart';
import 'features/groups/presentation/bloc/group_bloc.dart';
import 'features/expenses/data/category_repository.dart';
import 'features/expenses/data/expense_repository.dart';
import 'features/expenses/presentation/bloc/expense_bloc.dart';
import 'features/settlements/data/settlement_repository.dart';
import 'features/settlements/presentation/bloc/settlement_bloc.dart';
import 'features/settings/presentation/cubit/settings_cubit.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables first so FirebaseService can read FIREBASE_* keys if provided
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // If .env is missing or unreadable, default safe fallback is handled in services
  }

  // Initialize Firebase (Auth + Cloud Firestore Realtime) when configured
  try {
    await FirebaseService.instance.init();
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }

  // Initialize SQLite database (local fallback & caches)
  try {
    await DatabaseService.instance.init();
  } catch (e) {
    debugPrint('Database init error: $e');
  }

  runApp(const SplitBillApp());
}

class SplitBillApp extends StatelessWidget {
  const SplitBillApp({super.key});

  @override
  Widget build(BuildContext context) {
    final authRepository = AuthRepositoryImpl();
    final groupRepository = GroupRepositoryImpl();
    final expenseRepository = ExpenseRepositoryImpl();
    final settlementRepository = SettlementRepositoryImpl();
    final categoryRepository = CategoryRepositoryImpl();
    final contactRepository = ContactRepositoryImpl();

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<GroupRepository>.value(value: groupRepository),
        RepositoryProvider<ExpenseRepository>.value(value: expenseRepository),
        RepositoryProvider<SettlementRepository>.value(
          value: settlementRepository,
        ),
        RepositoryProvider<CategoryRepository>.value(value: categoryRepository),
        RepositoryProvider<ContactRepository>.value(value: contactRepository),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<SettingsCubit>(
            create: (_) => SettingsCubit(),
          ),
          BlocProvider<AuthBloc>(
            create: (_) => AuthBloc(authRepository: authRepository),
          ),
          BlocProvider<GroupBloc>(
            create: (_) => GroupBloc(
              groupRepository: groupRepository,
              expenseRepository: expenseRepository,
            ),
          ),
          BlocProvider<ExpenseBloc>(
            create: (_) => ExpenseBloc(expenseRepository: expenseRepository),
          ),
          BlocProvider<SettlementBloc>(
            create: (_) =>
                SettlementBloc(settlementRepository: settlementRepository),
          ),
        ],
        child: BlocListener<AuthBloc, AuthState>(
          listener: (context, authState) {
            if (authState is Authenticated) {
              context
                  .read<GroupBloc>()
                  .add(WatchGroupsEvent(userId: authState.user.id));
            } else if (authState is Unauthenticated) {
              context.read<GroupBloc>().add(const StopGroupsWatchEvent());
              context.read<ExpenseBloc>().add(const StopExpensesWatchEvent());
              context
                  .read<SettlementBloc>()
                  .add(const StopSettlementsWatchEvent());
            }
          },
          child: BlocBuilder<SettingsCubit, SettingsState>(
            builder: (context, settingsState) {
              return MaterialApp(
                title: 'Split Bill',
                debugShowCheckedModeBanner: false,
                themeMode: settingsState.themeMode,
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                initialRoute: AppRoutes.splash,
                onGenerateRoute: AppRoutes.onGenerateRoute,
              );
            },
          ),
        ),
      ),
    );
  }
}
