import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../expenses/data/expense_repository.dart';
import '../../../expenses/domain/models/expense_model.dart';
import '../../data/group_repository.dart';
import '../../domain/models/group_model.dart';

// EVENTS
abstract class GroupEvent extends Equatable {
  const GroupEvent();
  @override
  List<Object?> get props => [];
}

class LoadGroupsEvent extends GroupEvent {}

class CreateGroupEvent extends GroupEvent {
  final String name;
  final String category;
  final String iconName;
  final String createdBy;
  final String? description;
  final List<GroupMemberModel> members;
  final double? initialAmount;
  final String? payerId;
  final String? payerName;
  final String splitType;
  final Map<String, double>? memberShares;

  const CreateGroupEvent({
    required this.name,
    required this.category,
    required this.iconName,
    required this.createdBy,
    this.description,
    required this.members,
    this.initialAmount,
    this.payerId,
    this.payerName,
    this.splitType = 'EQUAL',
    this.memberShares,
  });

  @override
  List<Object?> get props => [
        name,
        category,
        iconName,
        createdBy,
        description,
        members,
        initialAmount,
        payerId,
        payerName,
        splitType,
        memberShares,
      ];
}

class SelectGroupEvent extends GroupEvent {
  final String groupId;
  const SelectGroupEvent(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class DeleteGroupEvent extends GroupEvent {
  final String groupId;
  const DeleteGroupEvent(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class AddGroupMembersEvent extends GroupEvent {
  final String groupId;
  final List<GroupMemberModel> members;
  const AddGroupMembersEvent({required this.groupId, required this.members});
  @override
  List<Object?> get props => [groupId, members];
}

// STATES
abstract class GroupState extends Equatable {
  const GroupState();
  @override
  List<Object?> get props => [];
}

class GroupInitial extends GroupState {}

class GroupLoading extends GroupState {}

class GroupLoaded extends GroupState {
  final List<GroupModel> groups;
  final GroupModel? selectedGroup;

  const GroupLoaded({required this.groups, this.selectedGroup});

  double get totalDebt => groups.fold<double>(0, (sum, g) => sum + g.userDebt);
  double get totalCredit => groups.fold<double>(0, (sum, g) => sum + g.userCredit);
  int get debtCount => groups.where((g) => g.userDebt > 0).length;
  int get creditCount => groups.where((g) => g.userCredit > 0).length;

  GroupLoaded copyWith({
    List<GroupModel>? groups,
    GroupModel? selectedGroup,
  }) {
    return GroupLoaded(
      groups: groups ?? this.groups,
      selectedGroup: selectedGroup ?? this.selectedGroup,
    );
  }

  @override
  List<Object?> get props => [groups, selectedGroup];
}

class GroupError extends GroupState {
  final String message;
  const GroupError(this.message);
  @override
  List<Object?> get props => [message];
}

// BLOC
class GroupBloc extends Bloc<GroupEvent, GroupState> {
  final GroupRepository groupRepository;
  final ExpenseRepository? expenseRepository;

  GroupBloc({
    required this.groupRepository,
    this.expenseRepository,
  }) : super(GroupInitial()) {
    on<LoadGroupsEvent>(_onLoadGroups);
    on<CreateGroupEvent>(_onCreateGroup);
    on<SelectGroupEvent>(_onSelectGroup);
    on<DeleteGroupEvent>(_onDeleteGroup);
    on<AddGroupMembersEvent>(_onAddGroupMembers);
  }

  Future<void> _onLoadGroups(LoadGroupsEvent event, Emitter<GroupState> emit) async {
    emit(GroupLoading());
    try {
      final groups = await groupRepository.getGroups();
      emit(GroupLoaded(groups: groups));
    } catch (e) {
      emit(GroupError('Gagal memuat grup: ${e.toString()}'));
    }
  }

  Future<void> _onCreateGroup(CreateGroupEvent event, Emitter<GroupState> emit) async {
    try {
      final newGroup = await groupRepository.createGroup(
        name: event.name,
        category: event.category,
        iconName: event.iconName,
        createdBy: event.createdBy,
        description: event.description,
        members: event.members,
      );

      final initialAmount = event.initialAmount ?? 0.0;
      if (initialAmount > 0 && newGroup.members.isNotEmpty) {
        final expRepo = expenseRepository ?? ExpenseRepositoryImpl();
        final shares = event.memberShares;
        final List<ExpenseSplitModel> splits = [];

        if (shares != null && shares.isNotEmpty) {
          for (final member in newGroup.members) {
            final owed = shares[member.userId] ?? 0.0;
            if (owed > 0) {
              splits.add(ExpenseSplitModel(
                id: '',
                expenseId: '',
                userId: member.userId,
                userName: member.userName,
                amountOwed: owed,
              ));
            }
          }
        } else {
          final equalShare = initialAmount / newGroup.members.length;
          for (final member in newGroup.members) {
            splits.add(ExpenseSplitModel(
              id: '',
              expenseId: '',
              userId: member.userId,
              userName: member.userName,
              amountOwed: equalShare,
            ));
          }
        }

        final resolvedPayer = newGroup.members.firstWhere(
          (m) => m.userId == event.payerId,
          orElse: () => newGroup.members.first,
        );

        await expRepo.addExpense(
          ExpenseModel(
            id: '',
            groupId: newGroup.id,
            payerId: resolvedPayer.userId,
            payerName: event.payerName ?? resolvedPayer.userName,
            title: 'Patungan ${newGroup.name}',
            totalAmount: initialAmount,
            splitType: event.splitType,
            category: newGroup.category,
            note: newGroup.description,
            expenseDate: DateTime.now(),
            createdAt: DateTime.now(),
            splits: splits,
          ),
        );

        final refreshedGroups = await groupRepository.getGroups();
        final refreshedTarget = refreshedGroups.firstWhere(
          (g) => g.id == newGroup.id,
          orElse: () => newGroup,
        );
        emit(GroupLoaded(groups: refreshedGroups, selectedGroup: refreshedTarget));
        return;
      }

      final currentGroups = state is GroupLoaded ? (state as GroupLoaded).groups : <GroupModel>[];
      final updated = [newGroup, ...currentGroups];
      emit(GroupLoaded(groups: updated, selectedGroup: newGroup));
    } catch (e) {
      emit(GroupError('Gagal membuat grup: ${e.toString()}'));
    }
  }

  Future<void> _onSelectGroup(SelectGroupEvent event, Emitter<GroupState> emit) async {
    if (state is GroupLoaded) {
      final currentState = state as GroupLoaded;
      final group = currentState.groups.firstWhere(
        (g) => g.id == event.groupId,
        orElse: () => currentState.groups.first,
      );
      emit(currentState.copyWith(selectedGroup: group));
    }
  }

  Future<void> _onDeleteGroup(DeleteGroupEvent event, Emitter<GroupState> emit) async {
    try {
      await groupRepository.deleteGroup(event.groupId);
      if (state is GroupLoaded) {
        final currentGroups = (state as GroupLoaded).groups;
        final updated = currentGroups.where((g) => g.id != event.groupId).toList();
        final currentSelected = (state as GroupLoaded).selectedGroup;
        final newSelected = currentSelected?.id == event.groupId ? null : currentSelected;
        emit(GroupLoaded(groups: updated, selectedGroup: newSelected));
      } else {
        add(LoadGroupsEvent());
      }
    } catch (e) {
      emit(GroupError('Gagal menghapus grup: ${e.toString()}'));
    }
  }

  Future<void> _onAddGroupMembers(AddGroupMembersEvent event, Emitter<GroupState> emit) async {
    try {
      for (final member in event.members) {
        await groupRepository.addMember(event.groupId, member);
      }
      final groups = await groupRepository.getGroups();
      GroupModel? selected;
      for (final g in groups) {
        if (g.id == event.groupId) {
          selected = g;
          break;
        }
      }
      emit(GroupLoaded(groups: groups, selectedGroup: selected));
    } catch (e) {
      emit(GroupError('Gagal menambah anggota: ${e.toString()}'));
    }
  }
}
