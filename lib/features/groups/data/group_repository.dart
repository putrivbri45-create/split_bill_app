import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/database_service.dart';
import '../../../core/firebase/firebase_service.dart';
import '../../../core/firebase/firestore_group_stats.dart';
import '../domain/models/group_model.dart';

abstract class GroupRepository {
  Future<List<GroupModel>> getGroups({String? userId});
  Stream<List<GroupModel>> watchGroups({String? userId});
  Future<GroupModel> getGroupById(String id);
  Future<GroupModel> createGroup({
    required String name,
    required String category,
    required String iconName,
    required String createdBy,
    String? description,
    required List<GroupMemberModel> members,
  });
  Future<GroupModel> joinGroupByInviteCode({
    required String inviteCode,
    required GroupMemberModel member,
  });
  Future<void> addMember(String groupId, GroupMemberModel member);
  Future<void> deleteGroup(String id);
}

class GroupRepositoryImpl implements GroupRepository {
  final DatabaseService _db = DatabaseService.instance;
  final Uuid _uuid = const Uuid();
  final StreamController<String?> _localRefreshController =
      StreamController<String?>.broadcast();

  bool get _useFirebase => FirebaseService.instance.isFirebaseActive;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  String _resolveUserId(String? userId) {
    if (userId != null && userId.isNotEmpty) return userId;
    if (_useFirebase) {
      final fbUid = FirebaseAuth.instance.currentUser?.uid;
      if (fbUid != null && fbUid.isNotEmpty) return fbUid;
    }
    return 'user-putri-01';
  }

  // In-memory persistent seed matching stitch design mockups (local fallback)
  static final List<GroupModel> _mockGroups = [
    GroupModel(
      id: 'group-makan-malam-reuni',
      name: 'Makan Malam Reuni',
      category: 'Makanan',
      iconName: 'restaurant',
      createdBy: 'user-putri-01',
      createdAt: DateTime.now().subtract(const Duration(hours: 4)),
      memberCount: 4,
      expenseCount: 6,
      totalSpending: 400000.0,
      userDebt: 0.0,
      userCredit: 0.0,
      inviteCode: 'REUNI1',
      description: 'Split bill makan bersama setelah reuni angkatan.',
      members: const [
        GroupMemberModel(
          id: 'mem-1',
          groupId: 'group-makan-malam-reuni',
          userId: 'user-ani-02',
          role: 'admin',
          userName: 'Ani',
          avatarUrl:
              'https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0812-9988-7766',
          netBalance: 125000.0,
        ),
        GroupMemberModel(
          id: 'mem-2',
          groupId: 'group-makan-malam-reuni',
          userId: 'user-budi-03',
          role: 'member',
          userName: 'Budi',
          avatarUrl:
              'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0813-1122-3344',
          netBalance: -50000.0,
        ),
        GroupMemberModel(
          id: 'mem-3',
          groupId: 'group-makan-malam-reuni',
          userId: 'user-citra-04',
          role: 'member',
          userName: 'Citra',
          avatarUrl:
              'https://images.unsplash.com/photo-1517841905240-472988babdf9?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0815-5566-7788',
          netBalance: -75000.0,
        ),
        GroupMemberModel(
          id: 'mem-4',
          groupId: 'group-makan-malam-reuni',
          userId: 'user-putri-01',
          role: 'member',
          userName: 'Putri (Anda)',
          avatarUrl:
              'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0812-3456-7890',
          netBalance: 0.0,
        ),
      ],
    ),
    GroupModel(
      id: 'group-liburan-jogja',
      name: 'Liburan Jogja',
      category: 'Liburan',
      iconName: 'flight',
      createdBy: 'user-putri-01',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      memberCount: 5,
      expenseCount: 12,
      totalSpending: 1250000.0,
      userDebt: 0.0,
      userCredit: 75000.0,
      inviteCode: 'JOGJA2',
      description: 'Trip akhir pekan ke Malioboro dan pantai Selatan.',
      members: const [
        GroupMemberModel(
          id: 'mem-j1',
          groupId: 'group-liburan-jogja',
          userId: 'user-putri-01',
          role: 'admin',
          userName: 'Putri (Anda)',
          avatarUrl:
              'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0812-3456-7890',
          netBalance: 75000.0,
        ),
        GroupMemberModel(
          id: 'mem-j2',
          groupId: 'group-liburan-jogja',
          userId: 'user-budi-03',
          role: 'member',
          userName: 'Budi',
          avatarUrl:
              'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0813-1122-3344',
          netBalance: -75000.0,
        ),
        GroupMemberModel(
          id: 'mem-j3',
          groupId: 'group-liburan-jogja',
          userId: 'user-citra-04',
          role: 'member',
          userName: 'Citra',
          avatarUrl:
              'https://images.unsplash.com/photo-1517841905240-472988babdf9?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0815-5566-7788',
          netBalance: 0.0,
        ),
      ],
    ),
    GroupModel(
      id: 'group-kost-bulanan',
      name: 'Kost Bulanan & Wifi',
      category: 'Rumah Tangga',
      iconName: 'home',
      createdBy: 'user-citra-04',
      createdAt: DateTime.now().subtract(const Duration(days: 15)),
      memberCount: 3,
      expenseCount: 4,
      totalSpending: 850000.0,
      userDebt: 0.0,
      userCredit: 0.0,
      inviteCode: 'KOST03',
      description: 'Split bill iuran wifi indihome & air galon bulanan kost.',
      members: const [
        GroupMemberModel(
          id: 'mem-k1',
          groupId: 'group-kost-bulanan',
          userId: 'user-putri-01',
          role: 'member',
          userName: 'Putri (Anda)',
          avatarUrl:
              'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0812-3456-7890',
          netBalance: 0.0,
        ),
        GroupMemberModel(
          id: 'mem-k2',
          groupId: 'group-kost-bulanan',
          userId: 'user-citra-04',
          role: 'admin',
          userName: 'Citra',
          avatarUrl:
              'https://images.unsplash.com/photo-1517841905240-472988babdf9?auto=format&fit=crop&w=200&q=80',
          phoneNumber: '0815-5566-7788',
          netBalance: 0.0,
        ),
      ],
    ),
  ];

  @override
  Stream<List<GroupModel>> watchGroups({String? userId}) {
    final currentUserId = _resolveUserId(userId);
    if (_useFirebase) {
      return _firestore
          .collection('groups')
          .where('member_ids', arrayContains: currentUserId)
          .snapshots()
          .map((snap) {
        final list = snap.docs
            .map(
              (doc) => FirestoreGroupStats.groupFromMap(
                doc.data(),
                doc.id,
                currentUserId: currentUserId,
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });
    }

    late final StreamController<List<GroupModel>> controller;
    StreamSubscription<String?>? sub;

    Future<void> emitCurrent() async {
      try {
        final groups = await getGroups(userId: currentUserId);
        if (!controller.isClosed) {
          controller.add(groups);
        }
      } catch (e, st) {
        if (!controller.isClosed) {
          controller.addError(e, st);
        }
      }
    }

    controller = StreamController<List<GroupModel>>(
      onListen: () {
        emitCurrent();
        sub = _localRefreshController.stream.listen((_) => emitCurrent());
      },
      onCancel: () {
        sub?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<List<GroupModel>> getGroups({String? userId}) async {
    final currentUserId = _resolveUserId(userId);

    if (_useFirebase) {
      final snap = await _firestore
          .collection('groups')
          .where('member_ids', arrayContains: currentUserId)
          .get();
      final list = snap.docs
          .map(
            (doc) => FirestoreGroupStats.groupFromMap(
              doc.data(),
              doc.id,
              currentUserId: currentUserId,
            ),
          )
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    }

    if (_db.isConfigured) {
      try {
        final res = await _db.query(
          "SELECT id, name, category, icon_name, created_by, created_at, description, invite_code FROM groups ORDER BY created_at DESC;",
        );
        if (res.isNotEmpty) {
          final List<GroupModel> groups = [];
          for (final row in res) {
            final gid = row[0].toString();

            final memRes = await _db.executeParams(
              '''
              SELECT 
                gm.id, gm.group_id, gm.user_id, gm.role, 
                COALESCE(gm.display_name, u.full_name, 'Member') AS name, 
                COALESCE(gm.phone_number, u.phone_number),
                u.avatar_url
              FROM group_members gm
              LEFT JOIN users u ON gm.user_id = u.id
              WHERE gm.group_id = \$1;
              ''',
              [gid],
            );

            final expStats = await _db.executeParams(
              "SELECT COUNT(*), COALESCE(SUM(total_amount), 0.0) FROM expenses WHERE group_id = \$1;",
              [gid],
            );
            final int expCount = expStats.isNotEmpty
                ? int.tryParse(expStats.first[0]?.toString() ?? '0') ?? 0
                : 0;
            final double totalSpending = expStats.isNotEmpty
                ? double.tryParse(expStats.first[1]?.toString() ?? '0') ?? 0.0
                : 0.0;

            final paidRes = await _db.executeParams(
              "SELECT payer_id, COALESCE(SUM(total_amount), 0.0) FROM expenses WHERE group_id = \$1 AND payer_id IS NOT NULL GROUP BY payer_id;",
              [gid],
            );
            final Map<String, double> paidMap = {
              for (final r in paidRes)
                r[0].toString(): double.tryParse(r[1]?.toString() ?? '0') ?? 0.0
            };

            final owedRes = await _db.executeParams(
              '''
              SELECT s.user_id, COALESCE(SUM(s.amount_owed), 0.0) 
              FROM expense_splits s 
              JOIN expenses e ON s.expense_id = e.id 
              WHERE e.group_id = \$1
              GROUP BY s.user_id;
              ''',
              [gid],
            );
            final Map<String, double> owedMap = {
              for (final r in owedRes)
                r[0].toString(): double.tryParse(r[1]?.toString() ?? '0') ?? 0.0
            };

            final sentRes = await _db.executeParams(
              "SELECT debtor_id, COALESCE(SUM(amount), 0.0) FROM settlements WHERE group_id = \$1 AND status = 'COMPLETED' GROUP BY debtor_id;",
              [gid],
            );
            final Map<String, double> sentMap = {
              for (final r in sentRes)
                r[0].toString(): double.tryParse(r[1]?.toString() ?? '0') ?? 0.0
            };

            final recvRes = await _db.executeParams(
              "SELECT creditor_id, COALESCE(SUM(amount), 0.0) FROM settlements WHERE group_id = \$1 AND status = 'COMPLETED' GROUP BY creditor_id;",
              [gid],
            );
            final Map<String, double> recvMap = {
              for (final r in recvRes)
                r[0].toString(): double.tryParse(r[1]?.toString() ?? '0') ?? 0.0
            };

            final members = memRes.map((m) {
              final uid = m[2].toString();
              final paid = paidMap[uid] ?? 0.0;
              final owed = owedMap[uid] ?? 0.0;
              final sent = sentMap[uid] ?? 0.0;
              final recv = recvMap[uid] ?? 0.0;

              final rawNet = (paid + sent) - (owed + recv);
              final net = double.parse(rawNet.toStringAsFixed(2)) == -0.0
                  ? 0.0
                  : double.parse(rawNet.toStringAsFixed(2));

              return GroupMemberModel(
                id: m[0].toString(),
                groupId: m[1].toString(),
                userId: uid,
                role: m[3]?.toString() ?? 'member',
                userName: m[4]?.toString() ?? 'Member',
                phoneNumber: m[5]?.toString(),
                avatarUrl: m[6]?.toString(),
                netBalance: net,
              );
            }).toList();

            final userPaid = paidMap[currentUserId] ?? 0.0;
            final userOwed = owedMap[currentUserId] ?? 0.0;
            final userSent = sentMap[currentUserId] ?? 0.0;
            final userRecv = recvMap[currentUserId] ?? 0.0;
            final rawUserNet = (userPaid + userSent) - (userOwed + userRecv);
            final userNet =
                double.parse(rawUserNet.toStringAsFixed(2)) == -0.0
                    ? 0.0
                    : double.parse(rawUserNet.toStringAsFixed(2));

            final double userCredit = userNet > 0.001 ? userNet : 0.0;
            final double userDebt = userNet < -0.001 ? -userNet : 0.0;

            groups.add(GroupModel(
              id: gid,
              name: row[1].toString(),
              category: row[2]?.toString() ?? 'Makanan',
              iconName: row[3]?.toString() ?? 'restaurant',
              createdBy: row[4]?.toString() ?? '',
              createdAt: row[5] != null
                  ? DateTime.tryParse(row[5].toString()) ?? DateTime.now()
                  : DateTime.now(),
              description: row[6]?.toString(),
              inviteCode: row[7]?.toString(),
              memberCount: members.length,
              expenseCount: expCount,
              totalSpending: totalSpending,
              userDebt: userDebt,
              userCredit: userCredit,
              members: members,
            ));
          }
          return groups;
        } else {
          return [];
        }
      } catch (e) {
        debugPrint('Error getting groups from SQLite: $e');
      }
    }
    return List.from(_mockGroups);
  }

  @override
  Future<GroupModel> getGroupById(String id) async {
    if (_useFirebase) {
      final doc = await _firestore.collection('groups').doc(id).get();
      if (doc.exists && doc.data() != null) {
        return FirestoreGroupStats.groupFromMap(
          doc.data()!,
          doc.id,
          currentUserId: _resolveUserId(null),
        );
      }
      throw Exception('Grup tidak ditemukan.');
    }

    final groups = await getGroups();
    return groups.firstWhere(
      (g) => g.id == id,
      orElse: () => _mockGroups.first,
    );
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
    final newId = 'group-${_uuid.v4().substring(0, 8)}';
    final now = DateTime.now();
    final inviteCode = FirestoreGroupStats.generateInviteCode();

    final populatedMembers = members.map((m) {
      return m.copyWith(
        id: 'mem-${_uuid.v4().substring(0, 8)}',
        groupId: newId,
      );
    }).toList();

    final newGroup = GroupModel(
      id: newId,
      name: name,
      category: category,
      iconName: iconName,
      createdBy: createdBy,
      createdAt: now,
      memberCount: populatedMembers.length,
      expenseCount: 0,
      totalSpending: 0.0,
      userDebt: 0.0,
      userCredit: 0.0,
      description: description,
      inviteCode: inviteCode,
      members: populatedMembers,
    );

    if (_useFirebase) {
      final memberIds = <String>{
        createdBy,
        ...populatedMembers.map((m) => m.userId),
      }.toList();
      final membersMap = <String, dynamic>{};
      final memberBalances = <String, double>{};
      for (final m in populatedMembers) {
        membersMap[m.userId] = FirestoreGroupStats.memberToMap(m);
        memberBalances[m.userId] = 0.0;
      }

      await _firestore.collection('groups').doc(newId).set({
        'id': newId,
        'name': name,
        'category': category,
        'icon_name': iconName,
        'created_by': createdBy,
        'created_at': Timestamp.fromDate(now),
        'description': description,
        'invite_code': inviteCode,
        'member_ids': memberIds,
        'members': membersMap,
        'member_balances': memberBalances,
        'total_spending': 0.0,
        'expense_count': 0,
      });

      return newGroup;
    }

    _mockGroups.insert(0, newGroup);

    if (_db.isConfigured) {
      try {
        await _db.executeParams(
          "INSERT INTO groups (id, name, category, icon_name, created_by, created_at, description, invite_code) VALUES (\$1, \$2, \$3, \$4, \$5, \$6, \$7, \$8);",
          [
            newId,
            name,
            category,
            iconName,
            createdBy,
            now.toIso8601String(),
            description,
            inviteCode,
          ],
        );
        for (final m in populatedMembers) {
          await _db.executeParams(
            "INSERT INTO group_members (id, group_id, user_id, role, display_name, phone_number) VALUES (\$1, \$2, \$3, \$4, \$5, \$6);",
            [m.id, newId, m.userId, m.role, m.userName, m.phoneNumber],
          );
        }
      } catch (e, st) {
        debugPrint('Error inserting group to SQLite: $e\n$st');
      }
    }

    _localRefreshController.add(newId);
    return newGroup;
  }

  @override
  Future<GroupModel> joinGroupByInviteCode({
    required String inviteCode,
    required GroupMemberModel member,
  }) async {
    final normalizedCode = inviteCode.trim().toUpperCase();
    if (normalizedCode.isEmpty) {
      throw Exception('Masukkan kode undangan grup.');
    }

    if (_useFirebase) {
      final snap = await _firestore
          .collection('groups')
          .where('invite_code', isEqualTo: normalizedCode)
          .limit(1)
          .get();

      if (snap.docs.isEmpty) {
        throw Exception('Grup dengan kode "$normalizedCode" tidak ditemukan.');
      }

      final doc = snap.docs.first;
      final groupRef = doc.reference;
      final data = doc.data();
      final existingMembers = (data['members'] as Map<String, dynamic>?) ?? {};

      if (!existingMembers.containsKey(member.userId)) {
        final newMember = member.copyWith(
          id: member.id.isEmpty ? 'mem-${_uuid.v4().substring(0, 8)}' : member.id,
          groupId: doc.id,
        );
        await groupRef.update({
          'member_ids': FieldValue.arrayUnion([newMember.userId]),
          'members.${newMember.userId}':
              FirestoreGroupStats.memberToMap(newMember),
          'member_balances.${newMember.userId}': 0.0,
        });
      }

      final refreshed = await groupRef.get();
      return FirestoreGroupStats.groupFromMap(
        refreshed.data() ?? data,
        refreshed.id,
        currentUserId: member.userId,
      );
    }

    // Local SQLite / mock fallback
    if (_db.isConfigured) {
      final res = await _db.executeParams(
        "SELECT id FROM groups WHERE UPPER(invite_code) = \$1 LIMIT 1;",
        [normalizedCode],
      );
      if (res.isNotEmpty) {
        final gid = res.first[0].toString();
        await addMember(gid, member);
        return getGroupById(gid);
      }
    }

    final idx = _mockGroups.indexWhere(
      (g) => (g.inviteCode ?? '').toUpperCase() == normalizedCode,
    );
    if (idx != -1) {
      final g = _mockGroups[idx];
      await addMember(g.id, member);
      return getGroupById(g.id);
    }

    throw Exception('Grup dengan kode "$normalizedCode" tidak ditemukan.');
  }

  @override
  Future<void> addMember(String groupId, GroupMemberModel member) async {
    final newId =
        member.id.isEmpty ? 'mem-${_uuid.v4().substring(0, 8)}' : member.id;
    final newUserId = member.userId.isEmpty
        ? 'user-${_uuid.v4().substring(0, 8)}'
        : member.userId;
    final populated =
        member.copyWith(id: newId, groupId: groupId, userId: newUserId);

    if (_useFirebase) {
      await _firestore.collection('groups').doc(groupId).update({
        'member_ids': FieldValue.arrayUnion([populated.userId]),
        'members.${populated.userId}':
            FirestoreGroupStats.memberToMap(populated),
        'member_balances.${populated.userId}': 0.0,
      });
      return;
    }

    final idx = _mockGroups.indexWhere((g) => g.id == groupId);
    if (idx != -1) {
      final existing = _mockGroups[idx];
      if (!existing.members.any((m) => m.userId == populated.userId)) {
        final updatedList = List<GroupMemberModel>.from(existing.members)
          ..add(populated);
        _mockGroups[idx] = existing.copyWith(
          members: updatedList,
          memberCount: updatedList.length,
        );
      }
    }

    if (_db.isConfigured) {
      try {
        await _db.executeParams(
          "INSERT OR IGNORE INTO group_members (id, group_id, user_id, role, display_name, phone_number, joined_at) VALUES (\$1, \$2, \$3, \$4, \$5, \$6, \$7);",
          [
            populated.id,
            groupId,
            populated.userId,
            populated.role,
            populated.userName,
            populated.phoneNumber,
            DateTime.now().toIso8601String(),
          ],
        );
      } catch (e) {
        debugPrint('Error adding member to SQLite: $e');
      }
    }

    _localRefreshController.add(groupId);
  }

  @override
  Future<void> deleteGroup(String id) async {
    if (_useFirebase) {
      final groupRef = _firestore.collection('groups').doc(id);
      final expSnap = await groupRef.collection('expenses').get();
      for (final d in expSnap.docs) {
        await d.reference.delete();
      }
      final stlSnap = await groupRef.collection('settlements').get();
      for (final d in stlSnap.docs) {
        await d.reference.delete();
      }
      await groupRef.delete();
      return;
    }

    _mockGroups.removeWhere((g) => g.id == id);

    if (_db.isConfigured) {
      try {
        await _db.executeParams("DELETE FROM groups WHERE id = \$1;", [id]);
      } catch (_) {}
    }

    _localRefreshController.add(id);
  }
}
