import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patungan/config/theme.dart';
import 'package:patungan/core/database/database_service.dart';
import 'package:patungan/features/auth/data/auth_repository.dart';
import 'package:patungan/features/auth/domain/models/user_model.dart';
import 'package:patungan/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:patungan/features/expenses/data/expense_repository.dart';
import 'package:patungan/features/expenses/domain/models/expense_model.dart';
import 'package:patungan/features/expenses/presentation/bloc/expense_bloc.dart';
import 'package:patungan/features/groups/data/group_repository.dart';
import 'package:patungan/features/groups/domain/models/group_model.dart';
import 'package:patungan/features/groups/presentation/bloc/group_bloc.dart';
import 'package:patungan/features/groups/presentation/screens/create_group_screen.dart';
import 'package:patungan/features/groups/presentation/screens/group_detail_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeAuthRepo implements AuthRepository {
  @override
  Future<UserModel?> getCurrentUser() async => UserModel(
        id: 'user-putri-01',
        email: 'putrivbri@splitbill.id',
        fullName: 'Putri Febri',
        phoneNumber: '0812-3456-7890',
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
  }) async =>
      throw UnimplementedError();
}

class _FakeGroupRepo implements GroupRepository {
  final List<GroupModel> groups = [];
  bool failOnCreate = false;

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
  }) async {
    if (failOnCreate) {
      throw Exception('Simulasi error simpan grup');
    }
    final created = GroupModel(
      id: 'grp-test-${groups.length + 1}',
      name: name,
      category: category,
      iconName: iconName,
      createdBy: createdBy,
      createdAt: DateTime.now(),
      memberCount: members.length,
      description: description,
      members: members,
    );
    groups.insert(0, created);
    return created;
  }

  @override
  Future<void> deleteGroup(String id) async {
    groups.removeWhere((g) => g.id == id);
  }

  @override
  Future<GroupModel> getGroupById(String id) async =>
      groups.firstWhere((g) => g.id == id);

  @override
  Future<List<GroupModel>> getGroups({String? userId}) async =>
      List.from(groups);

  @override
  Stream<List<GroupModel>> watchGroups({String? userId}) =>
      Stream.value(List.from(groups));

  @override
  Future<GroupModel> joinGroupByInviteCode({
    required String inviteCode,
    required GroupMemberModel member,
  }) async =>
      throw UnimplementedError();
}

class _FakeExpenseRepo implements ExpenseRepository {
  final List<ExpenseModel> savedExpenses = [];

  @override
  Future<ExpenseModel> addExpense(ExpenseModel expense) async {
    final saved = expense.copyWith(id: 'exp-test-${savedExpenses.length + 1}');
    savedExpenses.add(saved);
    return saved;
  }

  @override
  Future<void> deleteExpense(String expenseId, {String? groupId}) async {}

  @override
  Stream<List<ExpenseModel>> watchExpensesByGroup(String groupId) =>
      Stream.value(savedExpenses.where((e) => e.groupId == groupId).toList());

  @override
  Future<List<ExpenseModel>> getAllExpenses() async => List.from(savedExpenses);

  @override
  Future<List<ExpenseModel>> getExpensesByGroup(String groupId) async =>
      savedExpenses.where((e) => e.groupId == groupId).toList();

  @override
  Future<ExpenseModel> updateExpense(ExpenseModel expense) async => expense;
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseService.instance.init();
  });

  setUp(() {
    AppTheme.useGoogleFonts = false;
  });

  Widget wrapCreateGroup({
    required GroupBloc groupBloc,
    required AuthBloc authBloc,
  }) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: authBloc),
        BlocProvider<GroupBloc>.value(value: groupBloc),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const CreateGroupScreen(),
      ),
    );
  }

  testWidgets('CreateGroupScreen renders Nominal Patungan & Bagi Rata per-orang',
      (tester) async {
    final groupRepo = _FakeGroupRepo();
    final expenseRepo = _FakeExpenseRepo();
    final groupBloc = GroupBloc(
      groupRepository: groupRepo,
      expenseRepository: expenseRepo,
    );
    final authBloc = AuthBloc(authRepository: _FakeAuthRepo());

    await tester.pumpWidget(
      wrapCreateGroup(groupBloc: groupBloc, authBloc: authBloc),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Nominal Patungan'), findsOneWidget);
    expect(find.text('Pembagian Patungan'), findsOneWidget);
    expect(find.text('Bagi Rata'), findsOneWidget);
    expect(find.text('Per Orang (Kustom)'), findsOneWidget);
    expect(find.text('Anggota & Pembagian'), findsOneWidget);

    // Tap +200k chip -> 4 default members -> Rp 50.000 each
    await tester.ensureVisible(find.text('+200k'));
    await tester.pump();
    await tester.tap(find.text('+200k'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Rp 50.000'), findsNWidgets(4));
    expect(find.textContaining('Rp 200.000 dibagi rata ke 4 orang'), findsOneWidget);

    // Switch to Per Orang (Kustom) -> auto fills 50000 for each participating member
    await tester.ensureVisible(find.text('Per Orang (Kustom)'));
    await tester.pump();
    await tester.tap(find.text('Per Orang (Kustom)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Nominal patungan Putri'), findsOneWidget);
    expect(find.text('Nominal patungan Ani'), findsOneWidget);
    expect(find.text('Nominal patungan Budi'), findsOneWidget);
    expect(find.text('Nominal patungan Citra'), findsOneWidget);
    expect(find.text('Pembagian pas: Rp 200.000 ✓'), findsOneWidget);

    addTearDown(() async {
      await groupBloc.close();
      await authBloc.close();
    });
  });

  testWidgets(
      'CreateGroupScreen submits custom per-person shares and pops after GroupLoaded',
      (tester) async {
    final groupRepo = _FakeGroupRepo();
    final expenseRepo = _FakeExpenseRepo();
    final groupBloc = GroupBloc(
      groupRepository: groupRepo,
      expenseRepository: expenseRepo,
    );
    final authBloc = AuthBloc(authRepository: _FakeAuthRepo());

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: authBloc),
          BlocProvider<GroupBloc>.value(value: groupBloc),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CreateGroupScreen()),
                  );
                },
                child: const Text('Open Create'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Create'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Contoh: Makan Malam Reuni'),
      'Buka Puasa Bersama',
    );
    await tester.ensureVisible(find.text('+100k'));
    await tester.tap(find.text('+100k'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Per Orang (Kustom)'));
    await tester.tap(find.text('Per Orang (Kustom)'));
    await tester.pumpAndSettle();

    // Update Putri's share to 50000 and Ani's to 10000 -> total becomes 110000 (mismatch)
    await tester.ensureVisible(
      find.widgetWithText(TextField, 'Nominal patungan Putri'),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Nominal patungan Putri'),
      '50000',
    );
    await tester.ensureVisible(
      find.widgetWithText(TextField, 'Nominal patungan Ani'),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Nominal patungan Ani'),
      '10000',
    );
    await tester.pumpAndSettle();

    // Tap Samakan Total to sync nominal to 110000 -> 50k + 10k + 25k + 25k
    await tester.ensureVisible(find.text('Samakan Total'));
    await tester.tap(find.text('Samakan Total'));
    await tester.pumpAndSettle();
    expect(find.text('Pembagian pas: Rp 110.000 ✓'), findsOneWidget);

    await tester.ensureVisible(find.text('Buat Grup'));
    await tester.tap(find.text('Buat Grup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(groupRepo.groups.length, 1);
    expect(groupRepo.groups.first.name, 'Buka Puasa Bersama');
    expect(expenseRepo.savedExpenses.length, 1);
    expect(expenseRepo.savedExpenses.first.totalAmount, 110000.0);
    expect(expenseRepo.savedExpenses.first.splitType, 'EXACT');
    expect(expenseRepo.savedExpenses.first.splits.length, 4);
    expect(find.text('Open Create'), findsOneWidget);

    addTearDown(() async {
      await groupBloc.close();
      await authBloc.close();
    });
  });

  testWidgets('CreateGroupScreen stays open and shows error if GroupError emitted',
      (tester) async {
    final groupRepo = _FakeGroupRepo()..failOnCreate = true;
    final expenseRepo = _FakeExpenseRepo();
    final groupBloc = GroupBloc(
      groupRepository: groupRepo,
      expenseRepository: expenseRepo,
    );
    final authBloc = AuthBloc(authRepository: _FakeAuthRepo());

    await tester.pumpWidget(
      wrapCreateGroup(groupBloc: groupBloc, authBloc: authBloc),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Contoh: Makan Malam Reuni'),
      'Grup Gagal',
    );
    await tester.ensureVisible(find.text('Buat Grup'));
    await tester.tap(find.text('Buat Grup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Buat Grup Baru'), findsOneWidget);
    expect(find.textContaining('Gagal membuat grup'), findsOneWidget);

    addTearDown(() async {
      await groupBloc.close();
      await authBloc.close();
    });
  });

  testWidgets('GroupDetailScreen handles 1-character member name without RangeError',
      (tester) async {
    final groupRepo = _FakeGroupRepo();
    final expenseRepo = _FakeExpenseRepo();
    final groupBloc = GroupBloc(
      groupRepository: groupRepo,
      expenseRepository: expenseRepo,
    );
    final expenseBloc = ExpenseBloc(expenseRepository: expenseRepo);

    final group = GroupModel(
      id: 'grp-short-name',
      name: 'Short Name Group',
      category: 'Makanan',
      iconName: 'restaurant',
      createdBy: 'user-putri-01',
      createdAt: DateTime.now(),
      memberCount: 2,
      members: const [
        GroupMemberModel(
          id: 'm1',
          groupId: 'grp-short-name',
          userId: 'user-putri-01',
          role: 'admin',
          userName: 'Putri',
        ),
        GroupMemberModel(
          id: 'm2',
          groupId: 'grp-short-name',
          userId: 'user-a',
          role: 'member',
          userName: 'A',
        ),
      ],
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<GroupBloc>.value(value: groupBloc),
          BlocProvider<ExpenseBloc>.value(value: expenseBloc),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: GroupDetailScreen(group: group),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Short Name Group'), findsOneWidget);
    expect(find.text('A'), findsWidgets);

    addTearDown(() async {
      await groupBloc.close();
      await expenseBloc.close();
    });
  });

  test('GroupBloc CreateGroupEvent persists initial patungan & per-person splits in SQLite',
      () async {
    final groupRepo = GroupRepositoryImpl();
    final expenseRepo = ExpenseRepositoryImpl();
    final groupBloc = GroupBloc(
      groupRepository: groupRepo,
      expenseRepository: expenseRepo,
    );

    groupBloc.add(
      const CreateGroupEvent(
        name: 'Test Patungan SQLite',
        category: 'Makanan',
        iconName: 'restaurant',
        createdBy: 'user-putri-01',
        members: [
          GroupMemberModel(
            id: 'm1',
            groupId: '',
            userId: 'user-putri-01',
            role: 'admin',
            userName: 'Putri',
          ),
          GroupMemberModel(
            id: 'm2',
            groupId: '',
            userId: 'user-ani-02',
            role: 'member',
            userName: 'Ani',
          ),
        ],
        initialAmount: 100000,
        payerId: 'user-putri-01',
        payerName: 'Putri',
        splitType: 'EXACT',
        memberShares: {
          'user-putri-01': 30000,
          'user-ani-02': 70000,
        },
      ),
    );

    final loaded = await groupBloc.stream
        .firstWhere((state) => state is GroupLoaded || state is GroupError);
    expect(loaded, isA<GroupLoaded>());
    final created = (loaded as GroupLoaded).selectedGroup!;
    expect(created.name, 'Test Patungan SQLite');
    expect(created.totalSpending, 100000.0);
    expect(created.expenseCount, 1);

    final putri = created.members.firstWhere((m) => m.userId == 'user-putri-01');
    final ani = created.members.firstWhere((m) => m.userId == 'user-ani-02');
    expect(putri.netBalance, 70000.0);
    expect(ani.netBalance, -70000.0);

    // Cleanup SQLite test group
    await groupRepo.deleteGroup(created.id);
    await groupBloc.close();
  });
}
