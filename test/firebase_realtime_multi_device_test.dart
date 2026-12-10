import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patungan/config/theme.dart';
import 'package:patungan/core/firebase/firestore_group_stats.dart';
import 'package:patungan/features/auth/data/auth_repository.dart';
import 'package:patungan/features/auth/domain/models/user_model.dart';
import 'package:patungan/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:patungan/features/expenses/data/expense_repository.dart';
import 'package:patungan/features/expenses/domain/models/expense_model.dart';
import 'package:patungan/features/expenses/presentation/bloc/expense_bloc.dart';
import 'package:patungan/features/groups/data/group_repository.dart';
import 'package:patungan/features/groups/domain/models/group_model.dart';
import 'package:patungan/features/groups/presentation/bloc/group_bloc.dart';
import 'package:patungan/features/groups/presentation/widgets/join_group_dialog.dart';
import 'package:patungan/features/settlements/data/settlement_repository.dart';
import 'package:patungan/features/settlements/domain/models/settlement_model.dart';
import 'package:patungan/features/settlements/presentation/bloc/settlement_bloc.dart';

/// Shared in-memory reactive cloud backend simulating Cloud Firestore across
/// two separate Android devices (Device A & Device B).
class _SimulatedCloudBackend {
  final Map<String, Map<String, dynamic>> groupsDocs = {};
  final Map<String, List<ExpenseModel>> groupExpenses = {};
  final Map<String, List<SettlementModel>> groupSettlements = {};

  final StreamController<void> _changes = StreamController<void>.broadcast();

  void notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  void recompute(String groupId) {
    final doc = groupsDocs[groupId];
    if (doc == null) return;
    final memberIds =
        (doc['member_ids'] as List<dynamic>).map((e) => e.toString()).toList();
    final expenses = groupExpenses[groupId] ?? const [];
    final settlements = groupSettlements[groupId] ?? const [];

    final stats = FirestoreGroupStats.computeStats(
      memberIds: memberIds,
      expenses: expenses,
      settlements: settlements,
    );
    doc['total_spending'] = stats.totalSpending;
    doc['expense_count'] = stats.expenseCount;
    doc['member_balances'] = stats.memberBalances;
    notify();
  }

  void dispose() {
    _changes.close();
  }
}

class _CloudGroupRepo implements GroupRepository {
  final _SimulatedCloudBackend backend;
  final String deviceUserId;

  _CloudGroupRepo(this.backend, {required this.deviceUserId});

  @override
  Future<List<GroupModel>> getGroups({String? userId}) async {
    final uid = userId ?? deviceUserId;
    final list = <GroupModel>[];
    backend.groupsDocs.forEach((docId, data) {
      final memberIds =
          (data['member_ids'] as List<dynamic>).map((e) => e.toString());
      if (memberIds.contains(uid)) {
        list.add(
          FirestoreGroupStats.groupFromMap(data, docId, currentUserId: uid),
        );
      }
    });
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Stream<List<GroupModel>> watchGroups({String? userId}) {
    final uid = userId ?? deviceUserId;
    late StreamController<List<GroupModel>> controller;
    StreamSubscription<void>? sub;

    Future<void> emit() async {
      if (!controller.isClosed) {
        controller.add(await getGroups(userId: uid));
      }
    }

    controller = StreamController<List<GroupModel>>(
      onListen: () {
        emit();
        sub = backend._changes.stream.listen((_) => emit());
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<GroupModel> createGroup({
    required String name,
    required String category,
    required String iconName,
    required String createdBy,
    String? description,
    required List<GroupMemberModel> members,
  }) async {
    final id = 'grp-${backend.groupsDocs.length + 1}';
    const code = 'PTG999';
    final now = DateTime.now();
    final membersMap = <String, dynamic>{};
    final balances = <String, double>{};
    final memberIds = <String>{createdBy};

    for (final m in members) {
      memberIds.add(m.userId);
      membersMap[m.userId] = FirestoreGroupStats.memberToMap(m);
      balances[m.userId] = 0.0;
    }

    backend.groupsDocs[id] = {
      'id': id,
      'name': name,
      'category': category,
      'icon_name': iconName,
      'created_by': createdBy,
      'created_at': now.toIso8601String(),
      'description': description,
      'invite_code': code,
      'member_ids': memberIds.toList(),
      'members': membersMap,
      'member_balances': balances,
      'total_spending': 0.0,
      'expense_count': 0,
    };
    backend.notify();

    return FirestoreGroupStats.groupFromMap(
      backend.groupsDocs[id]!,
      id,
      currentUserId: createdBy,
    );
  }

  @override
  Future<GroupModel> joinGroupByInviteCode({
    required String inviteCode,
    required GroupMemberModel member,
  }) async {
    final normalized = inviteCode.trim().toUpperCase();
    final entry = backend.groupsDocs.entries.where((e) {
      return (e.value['invite_code']?.toString().toUpperCase() ?? '') ==
          normalized;
    }).firstOrNull;

    if (entry == null) {
      throw Exception('Grup dengan kode "$normalized" tidak ditemukan.');
    }

    final doc = entry.value;
    final memberIds =
        (doc['member_ids'] as List<dynamic>).map((e) => e.toString()).toList();
    if (!memberIds.contains(member.userId)) {
      memberIds.add(member.userId);
      doc['member_ids'] = memberIds;
      (doc['members'] as Map<String, dynamic>)[member.userId] =
          FirestoreGroupStats.memberToMap(member.copyWith(groupId: entry.key));
      (doc['member_balances'] as Map<String, double>)[member.userId] = 0.0;
      backend.notify();
    }

    return FirestoreGroupStats.groupFromMap(
      doc,
      entry.key,
      currentUserId: member.userId,
    );
  }

  @override
  Future<void> addMember(String groupId, GroupMemberModel member) async {}

  @override
  Future<void> deleteGroup(String id) async {
    backend.groupsDocs.remove(id);
    backend.notify();
  }

  @override
  Future<GroupModel> getGroupById(String id) async {
    return FirestoreGroupStats.groupFromMap(
      backend.groupsDocs[id]!,
      id,
      currentUserId: deviceUserId,
    );
  }
}

class _CloudExpenseRepo implements ExpenseRepository {
  final _SimulatedCloudBackend backend;
  _CloudExpenseRepo(this.backend);

  @override
  Future<ExpenseModel> addExpense(ExpenseModel expense) async {
    final list = backend.groupExpenses.putIfAbsent(expense.groupId, () => []);
    final saved = expense.copyWith(id: 'exp-${list.length + 1}');
    list.insert(0, saved);
    backend.recompute(expense.groupId);
    return saved;
  }

  @override
  Future<void> deleteExpense(String expenseId, {String? groupId}) async {
    if (groupId != null) {
      backend.groupExpenses[groupId]?.removeWhere((e) => e.id == expenseId);
      backend.recompute(groupId);
    }
  }

  @override
  Future<List<ExpenseModel>> getAllExpenses() async =>
      backend.groupExpenses.values.expand((e) => e).toList();

  @override
  Future<List<ExpenseModel>> getExpensesByGroup(String groupId) async =>
      List.from(backend.groupExpenses[groupId] ?? const []);

  @override
  Future<ExpenseModel> updateExpense(ExpenseModel expense) async => expense;

  @override
  Stream<List<ExpenseModel>> watchExpensesByGroup(String groupId) {
    late StreamController<List<ExpenseModel>> controller;
    StreamSubscription<void>? sub;

    void emit() {
      if (!controller.isClosed) {
        controller.add(List.from(backend.groupExpenses[groupId] ?? const []));
      }
    }

    controller = StreamController<List<ExpenseModel>>(
      onListen: () {
        emit();
        sub = backend._changes.stream.listen((_) => emit());
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }
}

class _CloudSettlementRepo implements SettlementRepository {
  final _SimulatedCloudBackend backend;
  _CloudSettlementRepo(this.backend);

  @override
  Future<List<SettlementModel>> getAllSettlements() async =>
      backend.groupSettlements.values.expand((e) => e).toList();

  @override
  Future<List<SettlementModel>> getSettlementsByGroup(String groupId) async =>
      List.from(backend.groupSettlements[groupId] ?? const []);

  @override
  Future<SettlementModel> recordSettlement(SettlementModel settlement) async {
    final list =
        backend.groupSettlements.putIfAbsent(settlement.groupId, () => []);
    final saved = settlement.copyWith(id: 'stl-${list.length + 1}');
    list.insert(0, saved);
    backend.recompute(settlement.groupId);
    return saved;
  }

  @override
  Stream<List<SettlementModel>> watchSettlementsByGroup(String groupId) {
    late StreamController<List<SettlementModel>> controller;
    StreamSubscription<void>? sub;

    void emit() {
      if (!controller.isClosed) {
        controller.add(
          List.from(backend.groupSettlements[groupId] ?? const []),
        );
      }
    }

    controller = StreamController<List<SettlementModel>>(
      onListen: () {
        emit();
        sub = backend._changes.stream.listen((_) => emit());
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }
}

class _TestAuthRepo implements AuthRepository {
  final UserModel user;
  _TestAuthRepo(this.user);

  @override
  Future<UserModel?> findUserByIdentifier(String query) async => null;

  @override
  Future<UserModel?> getCurrentUser() async => user;

  @override
  Future<UserModel> login(String identifier, String password) async => user;

  @override
  Future<void> logout() async {}

  @override
  Future<UserModel> register(
          String fullName, String phone, String email, String password) async =>
      user;

  @override
  Future<UserModel> updateProfile({
    required String fullName,
    required String phone,
    required String email,
    String? avatarUrl,
  }) async =>
      user;
}

Future<T> _waitForBlocState<T>(
  BlocBase<dynamic> bloc,
  bool Function(T state) predicate,
) async {
  final current = bloc.state;
  if (current is T && predicate(current)) return current;
  return await bloc.stream
      .where((s) => s is T && predicate(s))
      .cast<T>()
      .first;
}

void main() {
  setUp(() {
    AppTheme.useGoogleFonts = false;
  });

  test('FirestoreGroupStats computes personalized debt/credit & invite code', () {
    final doc = <String, dynamic>{
      'id': 'grp-1',
      'name': 'Trip Bali',
      'category': 'Liburan',
      'icon_name': 'flight',
      'created_by': 'uid-andi',
      'created_at': DateTime.now().toIso8601String(),
      'invite_code': 'BALI24',
      'member_ids': ['uid-andi', 'uid-budi'],
      'members': {
        'uid-andi': {
          'id': 'mem-andi',
          'user_id': 'uid-andi',
          'role': 'admin',
          'user_name': 'Andi',
        },
        'uid-budi': {
          'id': 'mem-budi',
          'user_id': 'uid-budi',
          'role': 'member',
          'user_name': 'Budi',
        },
      },
      'member_balances': {
        'uid-andi': 75000.0,
        'uid-budi': -75000.0,
      },
      'total_spending': 150000.0,
      'expense_count': 1,
    };

    final andiView = FirestoreGroupStats.groupFromMap(
      doc,
      'grp-1',
      currentUserId: 'uid-andi',
    );
    final budiView = FirestoreGroupStats.groupFromMap(
      doc,
      'grp-1',
      currentUserId: 'uid-budi',
    );

    expect(andiView.inviteCode, 'BALI24');
    expect(andiView.userCredit, 75000.0);
    expect(andiView.userDebt, 0.0);
    expect(budiView.userCredit, 0.0);
    expect(budiView.userDebt, 75000.0);
  });

  test(
      'Two separate Android devices synchronize group creation, invite code join, expense, and settlement in real time',
      () async {
    final cloud = _SimulatedCloudBackend();

    // Device A (Andi)
    final groupRepoA = _CloudGroupRepo(cloud, deviceUserId: 'uid-andi');
    final expRepoA = _CloudExpenseRepo(cloud);
    final groupBlocA = GroupBloc(
      groupRepository: groupRepoA,
      expenseRepository: expRepoA,
    );
    final expBlocA = ExpenseBloc(expenseRepository: expRepoA);
    final stlBlocA = SettlementBloc(
      settlementRepository: _CloudSettlementRepo(cloud),
    );

    // Device B (Budi)
    final groupRepoB = _CloudGroupRepo(cloud, deviceUserId: 'uid-budi');
    final expRepoB = _CloudExpenseRepo(cloud);
    final stlRepoB = _CloudSettlementRepo(cloud);
    final groupBlocB = GroupBloc(
      groupRepository: groupRepoB,
      expenseRepository: expRepoB,
    );
    final expBlocB = ExpenseBloc(expenseRepository: expRepoB);
    final stlBlocB = SettlementBloc(settlementRepository: stlRepoB);

    groupBlocA.add(const WatchGroupsEvent(userId: 'uid-andi'));
    groupBlocB.add(const WatchGroupsEvent(userId: 'uid-budi'));

    // 1. Device A creates a group
    groupBlocA.add(
      const CreateGroupEvent(
        name: 'Makan Siang Kantor',
        category: 'Makanan',
        iconName: 'restaurant',
        createdBy: 'uid-andi',
        members: [
          GroupMemberModel(
            id: 'mem-andi',
            groupId: '',
            userId: 'uid-andi',
            role: 'admin',
            userName: 'Andi',
          ),
        ],
      ),
    );

    final stateA1 = await _waitForBlocState<GroupLoaded>(
      groupBlocA,
      (s) => s.groups.isNotEmpty,
    );
    final createdGroup = stateA1.groups.first;
    expect(createdGroup.inviteCode, 'PTG999');

    // Device B does not see the group yet
    expect(
      groupBlocB.state is GroupLoaded
          ? (groupBlocB.state as GroupLoaded).groups
          : const [],
      isEmpty,
    );

    // 2. Device B joins using invite code PTG999
    groupBlocB.add(
      const JoinGroupByCodeEvent(
        inviteCode: 'PTG999',
        member: GroupMemberModel(
          id: 'mem-budi',
          groupId: '',
          userId: 'uid-budi',
          role: 'member',
          userName: 'Budi',
        ),
      ),
    );

    // Both devices now see 2 members in real time
    final stateBJoined = await _waitForBlocState<GroupLoaded>(
      groupBlocB,
      (s) => s.groups.length == 1 && s.groups.first.members.length == 2,
    );
    expect(stateBJoined.groups.first.members.length, 2);

    final stateAUpdatedMembers = await _waitForBlocState<GroupLoaded>(
      groupBlocA,
      (s) => s.groups.isNotEmpty && s.groups.first.members.length == 2,
    );
    expect(stateAUpdatedMembers.groups.first.name, 'Makan Siang Kantor');

    // Both devices open GroupDetail & SplitSummary streams
    expBlocA.add(WatchGroupExpensesEvent(createdGroup.id));
    expBlocB.add(WatchGroupExpensesEvent(createdGroup.id));
    stlBlocA.add(WatchSettlementsEvent(createdGroup.id));
    stlBlocB.add(WatchSettlementsEvent(createdGroup.id));

    // 3. Device A adds an expense of Rp 100.000 split equally between Andi & Budi
    expBlocA.add(
      AddExpenseEvent(
        ExpenseModel(
          id: '',
          groupId: createdGroup.id,
          payerId: 'uid-andi',
          payerName: 'Andi',
          title: 'Nasi Padang',
          totalAmount: 100000,
          expenseDate: DateTime.now(),
          createdAt: DateTime.now(),
          splits: const [
            ExpenseSplitModel(
              id: '',
              expenseId: '',
              userId: 'uid-andi',
              userName: 'Andi',
              amountOwed: 50000,
            ),
            ExpenseSplitModel(
              id: '',
              expenseId: '',
              userId: 'uid-budi',
              userName: 'Budi',
              amountOwed: 50000,
            ),
          ],
        ),
      ),
    );

    // Device B receives expense & updated debt in real time without manual refresh
    final expBState = await _waitForBlocState<ExpenseLoaded>(
      expBlocB,
      (s) => s.expenses.length == 1,
    );
    expect(expBState.expenses.first.title, 'Nasi Padang');

    final stateBWithDebt = await _waitForBlocState<GroupLoaded>(
      groupBlocB,
      (s) => s.groups.isNotEmpty && s.groups.first.userDebt == 50000.0,
    );
    expect(stateBWithDebt.groups.first.totalSpending, 100000.0);

    final stateAWithCredit = await _waitForBlocState<GroupLoaded>(
      groupBlocA,
      (s) => s.groups.isNotEmpty && s.groups.first.userCredit == 50000.0,
    );
    expect(stateAWithCredit.groups.first.userDebt, 0.0);

    // 4. Device B pays Rp 50.000 via QRIS settlement
    stlBlocB.add(
      RecordSettlementEvent(
        SettlementModel(
          id: '',
          groupId: createdGroup.id,
          debtorId: 'uid-budi',
          debtorName: 'Budi',
          creditorId: 'uid-andi',
          creditorName: 'Andi',
          amount: 50000,
          status: 'COMPLETED',
          method: 'QRIS Instan',
          settledAt: DateTime.now(),
        ),
      ),
    );

    // Device A receives the completed settlement and both balances settle to 0 in real time
    final stlAState = await _waitForBlocState<SettlementLoaded>(
      stlBlocA,
      (s) => s.settlements.length == 1,
    );
    expect(stlAState.settlements.first.status, 'COMPLETED');

    final settledA = await _waitForBlocState<GroupLoaded>(
      groupBlocA,
      (s) => s.groups.isNotEmpty && s.groups.first.userCredit == 0.0,
    );
    expect(settledA.groups.first.userDebt, 0.0);

    final settledB = await _waitForBlocState<GroupLoaded>(
      groupBlocB,
      (s) => s.groups.isNotEmpty && s.groups.first.userDebt == 0.0,
    );
    expect(settledB.groups.first.userCredit, 0.0);

    await groupBlocA.close();
    await groupBlocB.close();
    await expBlocA.close();
    await expBlocB.close();
    await stlBlocA.close();
    await stlBlocB.close();
    cloud.dispose();
  });

  testWidgets('showJoinGroupDialog shows error on invalid code and joins on valid code',
      (tester) async {
    final cloud = _SimulatedCloudBackend();
    final repoA = _CloudGroupRepo(cloud, deviceUserId: 'uid-andi');
    await repoA.createGroup(
      name: 'Kost Bersama',
      category: 'Rumah Tangga',
      iconName: 'home',
      createdBy: 'uid-andi',
      members: const [
        GroupMemberModel(
          id: 'mem-andi',
          groupId: '',
          userId: 'uid-andi',
          role: 'admin',
          userName: 'Andi',
        ),
      ],
    );

    final budiUser = UserModel(
      id: 'uid-budi',
      email: 'budi@test.com',
      fullName: 'Budi',
      createdAt: DateTime.now(),
    );
    final repoB = _CloudGroupRepo(cloud, deviceUserId: 'uid-budi');
    final authBloc = AuthBloc(authRepository: _TestAuthRepo(budiUser));
    authBloc.emit(Authenticated(budiUser));
    final groupBloc = GroupBloc(groupRepository: repoB);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<GroupRepository>.value(value: repoB),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<GroupBloc>.value(value: groupBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              '/group-detail': (_) => const Scaffold(body: Text('Group Detail Page')),
            },
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showJoinGroupDialog(context),
                  child: const Text('Open Join'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Join'));
    await tester.pumpAndSettle();

    // Try wrong invite code
    await tester.enterText(find.byType(TextField), 'WRONG1');
    await tester.tap(find.text('Gabung'));
    await tester.pumpAndSettle();

    expect(find.textContaining('tidak ditemukan'), findsOneWidget);

    // Enter valid invite code PTG999
    await tester.enterText(find.byType(TextField), 'ptg999');
    await tester.tap(find.text('Gabung'));
    await tester.pumpAndSettle();

    expect(find.text('Group Detail Page'), findsOneWidget);

    addTearDown(() async {
      await authBloc.close();
      await groupBloc.close();
      cloud.dispose();
    });
  });
}
