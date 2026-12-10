import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/expenses/domain/models/expense_model.dart';
import '../../features/groups/domain/models/group_model.dart';
import '../../features/settlements/domain/models/settlement_model.dart';

/// Shared Firestore mappers and group balance synchronization helpers.
class FirestoreGroupStats {
  FirestoreGroupStats._();

  static const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final Random _random = Random();

  /// Generates a readable 6-character uppercase invite code (e.g. `A7K9M2`).
  static String generateInviteCode() {
    return List.generate(
      6,
      (_) => _codeAlphabet[_random.nextInt(_codeAlphabet.length)],
    ).join();
  }

  static DateTime parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  static double _roundCurrency(double value) {
    final rounded = double.parse(value.toStringAsFixed(2));
    return rounded == -0.0 ? 0.0 : rounded;
  }

  /// Parses a Firestore `groups/{id}` document into [GroupModel] personalized
  /// for [currentUserId].
  static GroupModel groupFromMap(
    Map<String, dynamic> data,
    String docId, {
    required String currentUserId,
  }) {
    final rawMembers = data['members'];
    final rawBalances = data['member_balances'];

    final Map<String, double> balanceMap = {};
    if (rawBalances is Map) {
      rawBalances.forEach((key, value) {
        balanceMap[key.toString()] =
            double.tryParse(value?.toString() ?? '0') ?? 0.0;
      });
    }

    final List<GroupMemberModel> members = [];
    if (rawMembers is Map) {
      rawMembers.forEach((key, value) {
        if (value is Map) {
          final uid = value['user_id']?.toString() ?? key.toString();
          final rawNet = balanceMap[uid] ??
              double.tryParse(value['net_balance']?.toString() ?? '0') ??
              0.0;
          members.add(
            GroupMemberModel(
              id: value['id']?.toString() ?? 'mem-$uid',
              groupId: docId,
              userId: uid,
              role: value['role']?.toString() ?? 'member',
              userName: value['user_name']?.toString() ?? 'Member',
              avatarUrl: value['avatar_url']?.toString(),
              phoneNumber: value['phone_number']?.toString(),
              netBalance: _roundCurrency(rawNet),
            ),
          );
        }
      });
    }

    // Sort so creator/admin comes first, then alphabetically by name.
    final createdBy = data['created_by']?.toString() ?? '';
    members.sort((a, b) {
      if (a.userId == createdBy && b.userId != createdBy) return -1;
      if (b.userId == createdBy && a.userId != createdBy) return 1;
      return a.userName.toLowerCase().compareTo(b.userName.toLowerCase());
    });

    final userNet = _roundCurrency(balanceMap[currentUserId] ?? 0.0);
    final userCredit = userNet > 0.001 ? userNet : 0.0;
    final userDebt = userNet < -0.001 ? -userNet : 0.0;

    return GroupModel(
      id: docId,
      name: data['name']?.toString() ?? 'Grup Patungan',
      category: data['category']?.toString() ?? 'Makanan',
      iconName: data['icon_name']?.toString() ?? 'restaurant',
      createdBy: createdBy,
      createdAt: parseDate(data['created_at']),
      memberCount: members.length,
      expenseCount:
          int.tryParse(data['expense_count']?.toString() ?? '0') ?? 0,
      totalSpending:
          double.tryParse(data['total_spending']?.toString() ?? '0') ?? 0.0,
      userDebt: userDebt,
      userCredit: userCredit,
      members: members,
      description: data['description']?.toString(),
      inviteCode: data['invite_code']?.toString(),
    );
  }

  static Map<String, dynamic> memberToMap(GroupMemberModel member) {
    return {
      'id': member.id,
      'user_id': member.userId,
      'role': member.role,
      'user_name': member.userName,
      'avatar_url': member.avatarUrl,
      'phone_number': member.phoneNumber,
    };
  }

  static ExpenseModel expenseFromMap(Map<String, dynamic> data, String docId) {
    final rawSplits = data['splits'] as List<dynamic>? ?? const [];
    final splits = rawSplits.whereType<Map>().map((s) {
      return ExpenseSplitModel(
        id: s['id']?.toString() ?? '',
        expenseId: docId,
        userId: s['user_id']?.toString() ?? '',
        userName: s['user_name']?.toString() ?? 'Member',
        amountOwed: double.tryParse(s['amount_owed']?.toString() ?? '0') ?? 0.0,
        isSettled: s['is_settled'] == true || s['is_settled'] == 1,
      );
    }).toList();

    return ExpenseModel(
      id: docId,
      groupId: data['group_id']?.toString() ?? '',
      payerId: data['payer_id']?.toString(),
      payerName: data['payer_name']?.toString() ?? 'Member',
      title: data['title']?.toString() ?? '',
      totalAmount:
          double.tryParse(data['total_amount']?.toString() ?? '0') ?? 0.0,
      splitType: data['split_type']?.toString() ?? 'EQUAL',
      taxAmount:
          double.tryParse(data['tax_amount']?.toString() ?? '0') ?? 0.0,
      serviceCharge:
          double.tryParse(data['service_charge']?.toString() ?? '0') ?? 0.0,
      billImageUrl: data['bill_image_url']?.toString(),
      expenseDate: parseDate(data['expense_date']),
      createdAt: parseDate(data['created_at']),
      category: data['category']?.toString() ?? 'Makanan & Minuman',
      note: data['note']?.toString(),
      splits: splits,
    );
  }

  static Map<String, dynamic> expenseToMap(ExpenseModel expense) {
    return {
      'id': expense.id,
      'group_id': expense.groupId,
      'payer_id': expense.payerId,
      'payer_name': expense.payerName,
      'title': expense.title,
      'total_amount': expense.totalAmount,
      'split_type': expense.splitType,
      'tax_amount': expense.taxAmount,
      'service_charge': expense.serviceCharge,
      'bill_image_url': expense.billImageUrl,
      'expense_date': Timestamp.fromDate(expense.expenseDate),
      'created_at': Timestamp.fromDate(expense.createdAt),
      'category': expense.category,
      'note': expense.note,
      'splits': expense.splits
          .map(
            (s) => {
              'id': s.id,
              'expense_id': expense.id,
              'user_id': s.userId,
              'user_name': s.userName,
              'amount_owed': s.amountOwed,
              'is_settled': s.isSettled,
            },
          )
          .toList(),
    };
  }

  static SettlementModel settlementFromMap(
    Map<String, dynamic> data,
    String docId,
  ) {
    return SettlementModel(
      id: docId,
      groupId: data['group_id']?.toString() ?? '',
      debtorId: data['debtor_id']?.toString() ?? '',
      debtorName: data['debtor_name']?.toString() ?? 'Debitur',
      creditorId: data['creditor_id']?.toString() ?? '',
      creditorName: data['creditor_name']?.toString() ?? 'Kreditur',
      amount: double.tryParse(data['amount']?.toString() ?? '0') ?? 0.0,
      proofImageUrl: data['proof_image_url']?.toString(),
      status: data['status']?.toString() ?? 'COMPLETED',
      settledAt: parseDate(data['settled_at']),
      method: data['method']?.toString(),
    );
  }

  static Map<String, dynamic> settlementToMap(SettlementModel settlement) {
    return {
      'id': settlement.id,
      'group_id': settlement.groupId,
      'debtor_id': settlement.debtorId,
      'debtor_name': settlement.debtorName,
      'creditor_id': settlement.creditorId,
      'creditor_name': settlement.creditorName,
      'amount': settlement.amount,
      'proof_image_url': settlement.proofImageUrl,
      'status': settlement.status,
      'settled_at': Timestamp.fromDate(settlement.settledAt),
      'method': settlement.method,
    };
  }

  /// Pure computation of per-member net balances and aggregate group stats
  /// from raw [expenses] and [settlements].
  static ({
    double totalSpending,
    int expenseCount,
    Map<String, double> memberBalances,
  }) computeStats({
    required Iterable<String> memberIds,
    required List<ExpenseModel> expenses,
    required List<SettlementModel> settlements,
  }) {
    final paidMap = <String, double>{};
    final owedMap = <String, double>{};
    final sentMap = <String, double>{};
    final recvMap = <String, double>{};
    final allIds = <String>{...memberIds};

    double totalSpending = 0.0;
    for (final exp in expenses) {
      totalSpending += exp.totalAmount;
      if (exp.payerId != null && exp.payerId!.isNotEmpty) {
        allIds.add(exp.payerId!);
        paidMap[exp.payerId!] = (paidMap[exp.payerId!] ?? 0.0) + exp.totalAmount;
      }
      for (final sp in exp.splits) {
        allIds.add(sp.userId);
        owedMap[sp.userId] = (owedMap[sp.userId] ?? 0.0) + sp.amountOwed;
      }
    }

    for (final stl in settlements) {
      if (stl.status.toUpperCase() != 'COMPLETED') continue;
      allIds.add(stl.debtorId);
      allIds.add(stl.creditorId);
      sentMap[stl.debtorId] = (sentMap[stl.debtorId] ?? 0.0) + stl.amount;
      recvMap[stl.creditorId] = (recvMap[stl.creditorId] ?? 0.0) + stl.amount;
    }

    final balances = <String, double>{};
    for (final uid in allIds) {
      final paid = paidMap[uid] ?? 0.0;
      final owed = owedMap[uid] ?? 0.0;
      final sent = sentMap[uid] ?? 0.0;
      final recv = recvMap[uid] ?? 0.0;
      balances[uid] = _roundCurrency((paid + sent) - (owed + recv));
    }

    return (
      totalSpending: _roundCurrency(totalSpending),
      expenseCount: expenses.length,
      memberBalances: balances,
    );
  }

  /// Recomputes `total_spending`, `expense_count`, and `member_balances` on the
  /// Firestore `groups/{groupId}` document so every listening device updates in
  /// real time.
  static Future<void> recomputeGroupStats(
    FirebaseFirestore firestore,
    String groupId,
  ) async {
    final groupRef = firestore.collection('groups').doc(groupId);
    final groupSnap = await groupRef.get();
    if (!groupSnap.exists) return;

    final data = groupSnap.data() ?? <String, dynamic>{};
    final memberIds = (data['member_ids'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();

    final expSnap = await groupRef.collection('expenses').get();
    final expenses = expSnap.docs
        .map((d) => expenseFromMap(d.data(), d.id))
        .toList();

    final stlSnap = await groupRef.collection('settlements').get();
    final settlements = stlSnap.docs
        .map((d) => settlementFromMap(d.data(), d.id))
        .toList();

    final stats = computeStats(
      memberIds: memberIds,
      expenses: expenses,
      settlements: settlements,
    );

    await groupRef.update({
      'total_spending': stats.totalSpending,
      'expense_count': stats.expenseCount,
      'member_balances': stats.memberBalances,
    });
  }
}
