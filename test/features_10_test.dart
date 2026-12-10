import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patungan/config/theme.dart';
import 'package:patungan/core/database/database_service.dart';
import 'package:patungan/features/auth/data/auth_repository.dart';
import 'package:patungan/features/auth/domain/models/user_model.dart';
import 'package:patungan/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:patungan/features/expenses/data/category_repository.dart';
import 'package:patungan/features/expenses/data/expense_repository.dart';
import 'package:patungan/features/expenses/domain/models/category_model.dart';
import 'package:patungan/features/expenses/domain/models/expense_model.dart';
import 'package:patungan/features/expenses/presentation/bloc/expense_bloc.dart';
import 'package:patungan/features/expenses/presentation/screens/edit_expense_screen.dart';
import 'package:patungan/features/expenses/presentation/screens/expense_categories_screen.dart';
import 'package:patungan/features/groups/data/contact_repository.dart';
import 'package:patungan/features/groups/data/group_repository.dart';
import 'package:patungan/features/groups/domain/models/contact_model.dart';
import 'package:patungan/features/groups/domain/models/group_model.dart';
import 'package:patungan/features/groups/presentation/bloc/group_bloc.dart';
import 'package:patungan/features/groups/presentation/screens/select_contacts_screen.dart';
import 'package:patungan/features/history/presentation/screens/transaction_history_screen.dart';
import 'package:patungan/features/profile/presentation/screens/profile_photo_screen.dart';
import 'package:patungan/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:patungan/features/settings/presentation/screens/settings_screen.dart';
import 'package:patungan/features/settlements/data/settlement_repository.dart';
import 'package:patungan/features/settlements/domain/models/settlement_model.dart';
import 'package:patungan/features/settlements/presentation/bloc/settlement_bloc.dart';
import 'package:patungan/features/settlements/presentation/screens/debt_summary_screen.dart';
import 'package:patungan/features/settlements/presentation/screens/payment_reminder_screen.dart';
import 'package:patungan/shared/widgets/app_avatar.dart';
import 'package:patungan/shared/widgets/delete_expense_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeAuthRepo implements AuthRepository {
  @override
  Future<UserModel?> getCurrentUser() async => UserModel(
        id: 'user-putri-01',
        email: 'putrivbri@splitbill.id',
        fullName: 'Putri Febri',
        phoneNumber: '0812 3456 7890',
        createdAt: DateTime.now(),
      );

  @override
  Future<UserModel> login(String identifier, String password) async =>
      throw UnimplementedError();

  @override
  Future<UserModel?> findUserByIdentifier(String query) async => null;

  @override
  Future<void> logout() async {}

  @override
  Future<UserModel> register(
          String fullName, String phone, String email, String password) async =>
      throw UnimplementedError();

  @override
  Future<UserModel> updateProfile({
    required String fullName,
    required String phone,
    required String email,
    String? avatarUrl,
  }) async {
    return UserModel(
      id: 'user-putri-01',
      email: email,
      fullName: fullName,
      phoneNumber: phone,
      avatarUrl: avatarUrl,
      createdAt: DateTime.now(),
    );
  }
}

class _FakeCategoryRepo implements CategoryRepository {
  final List<ExpenseCategoryModel> _items = [
    const ExpenseCategoryModel(
      id: 'cat-makanan',
      name: 'Makanan',
      iconName: 'restaurant',
      colorHex: 0xFFEA580C,
      isDefault: true,
    ),
    const ExpenseCategoryModel(
      id: 'cat-transportasi',
      name: 'Transportasi',
      iconName: 'directions_bus',
      colorHex: 0xFF0284C7,
      isDefault: true,
    ),
    const ExpenseCategoryModel(
      id: 'cat-belanja',
      name: 'Belanja',
      iconName: 'shopping_bag',
      colorHex: 0xFFE11D48,
      isDefault: true,
    ),
  ];

  @override
  Future<List<ExpenseCategoryModel>> getCategories() async => List.from(_items);

  @override
  Future<ExpenseCategoryModel> addCategory({
    required String name,
    required String iconName,
    required int colorHex,
  }) async {
    final added = ExpenseCategoryModel(
      id: 'cat-custom-${_items.length}',
      name: name,
      iconName: iconName,
      colorHex: colorHex,
    );
    _items.add(added);
    return added;
  }

  @override
  Future<void> deleteCategory(String id) async {
    _items.removeWhere((c) => c.id == id && !c.isDefault);
  }
}

class _FakeExpenseRepo implements ExpenseRepository {
  final List<ExpenseModel> _items = [
    ExpenseModel(
      id: 'exp-1',
      groupId: 'grp-1',
      payerId: 'user-ani-02',
      payerName: 'Ani',
      title: 'Makan di Restoran',
      totalAmount: 200000,
      category: 'Makanan',
      expenseDate: DateTime.now(),
      createdAt: DateTime.now(),
    ),
    ExpenseModel(
      id: 'exp-2',
      groupId: 'grp-1',
      payerId: 'user-putri-01',
      payerName: 'Putri',
      title: 'Biaya Parkir & Tips',
      totalAmount: 30000,
      category: 'Transportasi',
      expenseDate: DateTime.now(),
      createdAt: DateTime.now(),
    ),
  ];

  @override
  Future<ExpenseModel> addExpense(ExpenseModel expense) async => expense;

  @override
  Future<void> deleteExpense(String expenseId, {String? groupId}) async {
    _items.removeWhere((e) => e.id == expenseId);
  }

  @override
  Stream<List<ExpenseModel>> watchExpensesByGroup(String groupId) =>
      Stream.value(_items.where((e) => e.groupId == groupId).toList());

  @override
  Future<List<ExpenseModel>> getAllExpenses() async => List.from(_items);

  @override
  Future<List<ExpenseModel>> getExpensesByGroup(String groupId) async =>
      _items.where((e) => e.groupId == groupId).toList();

  @override
  Future<ExpenseModel> updateExpense(ExpenseModel expense) async => expense;
}

class _FakeSettlementRepo implements SettlementRepository {
  @override
  Future<List<SettlementModel>> getAllSettlements() async => [];

  @override
  Future<List<SettlementModel>> getSettlementsByGroup(String groupId) async => [];

  @override
  Stream<List<SettlementModel>> watchSettlementsByGroup(String groupId) =>
      Stream.value([]);

  @override
  Future<SettlementModel> recordSettlement(SettlementModel settlement) async =>
      settlement;
}

class _FakeGroupRepo implements GroupRepository {
  @override
  Future<void> addMember(String groupId, GroupMemberModel member) async {}

  @override
  Future<GroupModel> createGroup({
    required String name,
    required String category,
    required String iconName,
    required String createdBy,
    String? description,
    required List<GroupMemberModel> members,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> deleteGroup(String id) async {}

  @override
  Future<GroupModel> getGroupById(String id) async => throw UnimplementedError();

  @override
  Future<List<GroupModel>> getGroups({String? userId}) async => [];

  @override
  Stream<List<GroupModel>> watchGroups({String? userId}) => Stream.value([]);

  @override
  Future<GroupModel> joinGroupByInviteCode({
    required String inviteCode,
    required GroupMemberModel member,
  }) async =>
      throw UnimplementedError();
}

class _FakeContactRepo implements ContactRepository {
  final List<ContactModel> _contacts = const [
    ContactModel(
      id: 'cnt-andi',
      name: 'Andi Pratama',
      phoneNumber: '0812-1111-2222',
    ),
    ContactModel(
      id: 'cnt-budi',
      name: 'Budi Santoso',
      phoneNumber: '0813-3333-4444',
    ),
  ];

  @override
  Future<List<ContactModel>> getSavedContacts() async => List.from(_contacts);

  @override
  Future<List<ContactModel>> importDeviceContacts() async => [];

  @override
  Future<ContactModel> saveContact({
    required String name,
    required String phoneNumber,
    String? email,
    String source = 'local',
  }) async {
    return ContactModel(
      id: 'cnt-new',
      name: name,
      phoneNumber: phoneNumber,
      email: email,
      source: source,
    );
  }
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await DatabaseService.instance.init();
  });

  setUp(() {
    AppTheme.useGoogleFonts = false;
  });

  testWidgets('1. Dark Mode: SettingsScreen toggles theme via SettingsCubit',
      (tester) async {
    final settingsCubit = SettingsCubit();

    await tester.pumpWidget(
      BlocProvider<SettingsCubit>.value(
        value: settingsCubit,
        child: BlocBuilder<SettingsCubit, SettingsState>(
          builder: (context, state) {
            return MaterialApp(
              themeMode: state.themeMode,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              home: const SettingsScreen(),
            );
          },
        ),
      ),
    );

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('Mode Gelap'), findsOneWidget);
    expect(find.text('Mode Terang Aktif'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(settingsCubit.state.isDarkMode, isTrue);
    expect(find.text('Mode Gelap Aktif'), findsOneWidget);
  });

  test('2 & 3. Edit & Delete Pengeluaran persist properly in SQLite', () async {
    final expenseRepo = ExpenseRepositoryImpl();
    final created = await expenseRepo.addExpense(
      ExpenseModel(
        id: '',
        groupId: 'group-makan-malam-reuni',
        payerId: 'user-putri-01',
        payerName: 'Putri',
        title: 'Snack Test',
        totalAmount: 40000,
        category: 'Makanan',
        expenseDate: DateTime.now(),
        createdAt: DateTime.now(),
        splits: const [
          ExpenseSplitModel(
            id: '',
            expenseId: '',
            userId: 'user-putri-01',
            userName: 'Putri',
            amountOwed: 20000,
          ),
          ExpenseSplitModel(
            id: '',
            expenseId: '',
            userId: 'user-budi-03',
            userName: 'Budi',
            amountOwed: 20000,
          ),
        ],
      ),
    );

    final updated = await expenseRepo.updateExpense(
      created.copyWith(
        title: 'Makan Siang Update',
        totalAmount: 60000,
        category: 'Belanja',
        splits: created.splits
            .map((s) => s.copyWith(amountOwed: 30000))
            .toList(),
      ),
    );

    final groupExpensesAfterEdit =
        await expenseRepo.getExpensesByGroup('group-makan-malam-reuni');
    final fetched =
        groupExpensesAfterEdit.firstWhere((e) => e.id == updated.id);
    expect(fetched.title, 'Makan Siang Update');
    expect(fetched.totalAmount, 60000);
    expect(fetched.category, 'Belanja');
    expect(fetched.splits.first.amountOwed, 30000);

    await expenseRepo.deleteExpense(updated.id);
    final groupExpensesAfterDelete =
        await expenseRepo.getExpensesByGroup('group-makan-malam-reuni');
    expect(groupExpensesAfterDelete.any((e) => e.id == updated.id), isFalse);
  });

  testWidgets('2 & 3. EditExpenseScreen & DeleteExpenseDialog render and work',
      (tester) async {
    final expenseBloc = ExpenseBloc(expenseRepository: _FakeExpenseRepo());
    final groupBloc = GroupBloc(groupRepository: _FakeGroupRepo());

    final sample = ExpenseModel(
      id: 'exp-ui-test',
      groupId: 'group-makan-malam-reuni',
      payerId: 'user-putri-01',
      payerName: 'Putri',
      title: 'Makan Siang',
      totalAmount: 35000,
      category: 'Makanan',
      expenseDate: DateTime.now(),
      createdAt: DateTime.now(),
    );

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<CategoryRepository>.value(
              value: _FakeCategoryRepo()),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider<ExpenseBloc>.value(value: expenseBloc),
            BlocProvider<GroupBloc>.value(value: groupBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: EditExpenseScreen(expense: sample),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit Pengeluaran'), findsOneWidget);
    expect(find.text('Makan Siang'), findsOneWidget);
    expect(find.text('Simpan Perubahan'), findsOneWidget);

    bool? confirmed;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                confirmed = await showDeleteExpenseDialog(
                  context,
                  transactionTitle: 'Makan Siang',
                );
              },
              child: const Text('Trigger'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsOneWidget);
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });

  testWidgets('4 & 5. FilterTransactionsScreen & TransactionHistoryScreen search/filter',
      (tester) async {
    final expenseRepo = _FakeExpenseRepo();
    final settlementRepo = _FakeSettlementRepo();
    final categoryRepo = _FakeCategoryRepo();
    final expenseBloc = ExpenseBloc(expenseRepository: expenseRepo);
    final settlementBloc = SettlementBloc(settlementRepository: settlementRepo);
    final groupBloc = GroupBloc(groupRepository: _FakeGroupRepo());

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ExpenseRepository>.value(value: expenseRepo),
          RepositoryProvider<SettlementRepository>.value(value: settlementRepo),
          RepositoryProvider<CategoryRepository>.value(value: categoryRepo),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider<ExpenseBloc>.value(value: expenseBloc),
            BlocProvider<SettlementBloc>.value(value: settlementBloc),
            BlocProvider<GroupBloc>.value(value: groupBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const TransactionHistoryScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    expect(find.text('Makan di Restoran'), findsOneWidget);

    // Search for "Parkir"
    await tester.enterText(find.byType(TextField), 'Parkir');
    await tester.pumpAndSettle();
    expect(find.text('Biaya Parkir & Tips'), findsOneWidget);
    expect(find.text('Makan di Restoran'), findsNothing);

    // Open Filter Screen
    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Filter Transaksi'), findsOneWidget);
    expect(find.text('Rentang Tanggal'), findsOneWidget);
    expect(find.text('Terapkan Filter'), findsOneWidget);
  });

  testWidgets('6 & 7. DebtSummaryScreen copies summary & PaymentReminderScreen lists debtors',
      (tester) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });

    final group = GroupModel(
      id: 'grp-1',
      name: 'Makan Siang Tim',
      createdBy: 'user-putri-01',
      createdAt: DateTime.now(),
      members: const [
        GroupMemberModel(
          id: 'm1',
          groupId: 'grp-1',
          userId: 'user-putri-01',
          userName: 'Putri',
          netBalance: 275000,
        ),
        GroupMemberModel(
          id: 'm2',
          groupId: 'grp-1',
          userId: 'user-budi-03',
          userName: 'Budi',
          netBalance: -100000,
        ),
        GroupMemberModel(
          id: 'm3',
          groupId: 'grp-1',
          userId: 'user-citra-04',
          userName: 'Citra',
          netBalance: -75000,
        ),
        GroupMemberModel(
          id: 'm4',
          groupId: 'grp-1',
          userId: 'user-dimas-05',
          userName: 'Dimas',
          netBalance: -100000,
        ),
      ],
    );

    final groupBloc = GroupBloc(groupRepository: _FakeGroupRepo());
    final settlementBloc =
        SettlementBloc(settlementRepository: _FakeSettlementRepo());

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<GroupBloc>.value(value: groupBloc),
          BlocProvider<SettlementBloc>.value(value: settlementBloc),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: DebtSummaryScreen(group: group),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ringkasan Utang'), findsOneWidget);
    expect(find.text('Total Utang Bersama'), findsOneWidget);
    expect(find.text('Rp 275.000'), findsOneWidget);

    await tester.tap(find.text('Salin Ringkasan'));
    await tester.pumpAndSettle();
    expect(copiedText, isNotNull);
    expect(copiedText, contains('Budi'));
    expect(copiedText, contains('275.000'));

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<GroupBloc>.value(value: groupBloc),
          BlocProvider<SettlementBloc>.value(value: settlementBloc),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: PaymentReminderScreen(group: group),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pengingat Pembayaran'), findsOneWidget);
    expect(find.text('Anggota yang belum membayar:'), findsOneWidget);
    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('Citra'), findsOneWidget);
    expect(find.text('Kirim Pengingat'), findsOneWidget);
  });

  test('8. CategoryRepository adds & deletes custom categories in SQLite',
      () async {
    final repo = CategoryRepositoryImpl();
    final initial = await repo.getCategories();
    expect(initial.any((c) => c.name == 'Makanan'), isTrue);
    expect(initial.any((c) => c.name == 'Transportasi'), isTrue);
    expect(initial.any((c) => c.name == 'Belanja'), isTrue);

    final added = await repo.addCategory(
      name: 'Kopi Test',
      iconName: 'local_cafe',
      colorHex: 0xFFEA580C,
    );

    final afterAdd = await repo.getCategories();
    expect(afterAdd.any((c) => c.id == added.id && c.name == 'Kopi Test'), isTrue);

    await repo.deleteCategory(added.id);
    final afterDelete = await repo.getCategories();
    expect(afterDelete.any((c) => c.id == added.id), isFalse);
  });

  testWidgets('8. ExpenseCategoriesScreen renders categories and Tambah Kategori',
      (tester) async {
    await tester.pumpWidget(
      RepositoryProvider<CategoryRepository>.value(
        value: _FakeCategoryRepo(),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ExpenseCategoriesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kategori Pengeluaran'), findsOneWidget);
    expect(find.text('Makanan'), findsOneWidget);
    expect(find.text('Transportasi'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('Tambah Kategori'), findsOneWidget);
  });

  testWidgets('9. ProfilePhotoScreen & AppAvatar render base64 album image',
      (tester) async {
    const pngBase64 =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
    final authBloc = AuthBloc(authRepository: _FakeAuthRepo());
    authBloc.emit(
      Authenticated(
        UserModel(
          id: 'user-putri-01',
          email: 'putrivbri@splitbill.id',
          fullName: 'Putri Febri',
          phoneNumber: '0812 3456 7890',
          avatarUrl: pngBase64,
          createdAt: DateTime.now(),
        ),
      ),
    );

    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProfilePhotoScreen(),
        ),
      ),
    );

    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Putri Febri'), findsOneWidget);
    expect(find.text('Ganti Foto'), findsOneWidget);
    expect(find.text('Album'), findsOneWidget);
    expect(find.byType(AppAvatar), findsOneWidget);
  });

  test('10. ContactRepository saves and reads contacts in SQLite', () async {
    final contactRepo = ContactRepositoryImpl();
    final saved = await contactRepo.saveContact(
      name: 'Zara Test',
      phoneNumber: '0899-0000-1111',
    );
    expect(saved.name, 'Zara Test');
    final all = await contactRepo.getSavedContacts();
    expect(all.any((c) => c.id == saved.id), isTrue);
  });

  testWidgets('10. SelectContactsScreen searches & returns selected contacts',
      (tester) async {
    final fakeContactRepo = _FakeContactRepo();
    List<ContactModel>? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                result = await Navigator.push<List<ContactModel>>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SelectContactsScreen(
                      contactRepository: fakeContactRepo,
                    ),
                  ),
                );
              },
              child: const Text('Open Contacts'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Contacts'));
    await tester.pumpAndSettle();

    expect(find.text('Pilih Kontak'), findsOneWidget);
    expect(find.text('Andi Pratama'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);

    await tester.tap(find.text('Andi Pratama'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambahkan Kontak (1)'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.length, 1);
    expect(result!.first.name, 'Andi Pratama');
  });
}
