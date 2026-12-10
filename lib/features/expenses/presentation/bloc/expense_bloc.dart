import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/expense_repository.dart';
import '../../domain/models/expense_model.dart';

// EVENTS
abstract class ExpenseEvent extends Equatable {
  const ExpenseEvent();
  @override
  List<Object?> get props => [];
}

class LoadGroupExpensesEvent extends ExpenseEvent {
  final String groupId;
  const LoadGroupExpensesEvent(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class WatchGroupExpensesEvent extends ExpenseEvent {
  final String groupId;
  const WatchGroupExpensesEvent(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class StopExpensesWatchEvent extends ExpenseEvent {
  const StopExpensesWatchEvent();
}

class _ExpensesStreamUpdatedEvent extends ExpenseEvent {
  final String groupId;
  final List<ExpenseModel> expenses;
  const _ExpensesStreamUpdatedEvent(this.groupId, this.expenses);
  @override
  List<Object?> get props => [groupId, expenses];
}

class _ExpensesStreamErrorEvent extends ExpenseEvent {
  final String message;
  const _ExpensesStreamErrorEvent(this.message);
  @override
  List<Object?> get props => [message];
}

class LoadAllExpensesEvent extends ExpenseEvent {}

class AddExpenseEvent extends ExpenseEvent {
  final ExpenseModel expense;
  const AddExpenseEvent(this.expense);
  @override
  List<Object?> get props => [expense];
}

class UpdateExpenseEvent extends ExpenseEvent {
  final ExpenseModel expense;
  const UpdateExpenseEvent(this.expense);
  @override
  List<Object?> get props => [expense];
}

class DeleteExpenseEvent extends ExpenseEvent {
  final String expenseId;
  final String? groupId;
  const DeleteExpenseEvent(this.expenseId, {this.groupId});
  @override
  List<Object?> get props => [expenseId, groupId];
}

// STATES
abstract class ExpenseState extends Equatable {
  const ExpenseState();
  @override
  List<Object?> get props => [];
}

class ExpenseInitial extends ExpenseState {}

class ExpenseLoading extends ExpenseState {}

class ExpenseLoaded extends ExpenseState {
  final List<ExpenseModel> expenses;
  final String? activeGroupId;

  const ExpenseLoaded({required this.expenses, this.activeGroupId});

  double get totalGroupSpending =>
      expenses.fold<double>(0, (sum, e) => sum + e.totalAmount);

  ExpenseLoaded copyWith({
    List<ExpenseModel>? expenses,
    String? activeGroupId,
  }) {
    return ExpenseLoaded(
      expenses: expenses ?? this.expenses,
      activeGroupId: activeGroupId ?? this.activeGroupId,
    );
  }

  @override
  List<Object?> get props => [expenses, activeGroupId];
}

class ExpenseError extends ExpenseState {
  final String message;
  const ExpenseError(this.message);
  @override
  List<Object?> get props => [message];
}

// BLOC
class ExpenseBloc extends Bloc<ExpenseEvent, ExpenseState> {
  final ExpenseRepository expenseRepository;
  StreamSubscription<List<ExpenseModel>>? _expensesSub;

  ExpenseBloc({required this.expenseRepository}) : super(ExpenseInitial()) {
    on<LoadGroupExpensesEvent>(_onLoadGroupExpenses);
    on<WatchGroupExpensesEvent>(_onWatchGroupExpenses);
    on<StopExpensesWatchEvent>(_onStopExpensesWatch);
    on<_ExpensesStreamUpdatedEvent>(_onStreamUpdated);
    on<_ExpensesStreamErrorEvent>(_onStreamError);
    on<LoadAllExpensesEvent>(_onLoadAllExpenses);
    on<AddExpenseEvent>(_onAddExpense);
    on<UpdateExpenseEvent>(_onUpdateExpense);
    on<DeleteExpenseEvent>(_onDeleteExpense);
  }

  Future<void> _onLoadGroupExpenses(
    LoadGroupExpensesEvent event,
    Emitter<ExpenseState> emit,
  ) async {
    emit(ExpenseLoading());
    try {
      final expenses =
          await expenseRepository.getExpensesByGroup(event.groupId);
      emit(ExpenseLoaded(expenses: expenses, activeGroupId: event.groupId));
    } catch (e) {
      emit(ExpenseError('Gagal memuat pengeluaran: ${e.toString()}'));
    }
  }

  Future<void> _onWatchGroupExpenses(
    WatchGroupExpensesEvent event,
    Emitter<ExpenseState> emit,
  ) async {
    await _expensesSub?.cancel();
    emit(ExpenseLoading());
    _expensesSub = expenseRepository.watchExpensesByGroup(event.groupId).listen(
          (list) => add(_ExpensesStreamUpdatedEvent(event.groupId, list)),
          onError: (e) =>
              add(_ExpensesStreamErrorEvent('Gagal sinkronisasi pengeluaran: $e')),
        );
  }

  Future<void> _onStopExpensesWatch(
    StopExpensesWatchEvent event,
    Emitter<ExpenseState> emit,
  ) async {
    await _expensesSub?.cancel();
    _expensesSub = null;
  }

  void _onStreamUpdated(
    _ExpensesStreamUpdatedEvent event,
    Emitter<ExpenseState> emit,
  ) {
    emit(ExpenseLoaded(
        expenses: event.expenses, activeGroupId: event.groupId));
  }

  void _onStreamError(
    _ExpensesStreamErrorEvent event,
    Emitter<ExpenseState> emit,
  ) {
    emit(ExpenseError(event.message));
  }

  Future<void> _onLoadAllExpenses(
    LoadAllExpensesEvent event,
    Emitter<ExpenseState> emit,
  ) async {
    emit(ExpenseLoading());
    try {
      final expenses = await expenseRepository.getAllExpenses();
      emit(ExpenseLoaded(expenses: expenses));
    } catch (e) {
      emit(ExpenseError('Gagal memuat semua pengeluaran: ${e.toString()}'));
    }
  }

  Future<void> _onAddExpense(
    AddExpenseEvent event,
    Emitter<ExpenseState> emit,
  ) async {
    try {
      final newExpense = await expenseRepository.addExpense(event.expense);
      final currentExpenses = state is ExpenseLoaded
          ? (state as ExpenseLoaded).expenses
          : <ExpenseModel>[];
      final currentGroup =
          state is ExpenseLoaded ? (state as ExpenseLoaded).activeGroupId : null;

      final updated = [
        newExpense,
        ...currentExpenses.where((e) => e.id != newExpense.id),
      ];
      emit(ExpenseLoaded(expenses: updated, activeGroupId: currentGroup));
    } catch (e) {
      emit(ExpenseError('Gagal menambahkan pengeluaran: ${e.toString()}'));
    }
  }

  Future<void> _onUpdateExpense(
    UpdateExpenseEvent event,
    Emitter<ExpenseState> emit,
  ) async {
    try {
      final updatedExpense = await expenseRepository.updateExpense(event.expense);
      if (state is ExpenseLoaded) {
        final current = state as ExpenseLoaded;
        final updatedList = current.expenses.map((e) {
          return e.id == updatedExpense.id ? updatedExpense : e;
        }).toList();
        emit(current.copyWith(expenses: updatedList));
      } else {
        emit(ExpenseLoaded(
            expenses: [updatedExpense], activeGroupId: updatedExpense.groupId));
      }
    } catch (e) {
      emit(ExpenseError('Gagal memperbarui pengeluaran: ${e.toString()}'));
    }
  }

  Future<void> _onDeleteExpense(
    DeleteExpenseEvent event,
    Emitter<ExpenseState> emit,
  ) async {
    try {
      final activeGroupId = event.groupId ??
          (state is ExpenseLoaded
              ? (state as ExpenseLoaded).activeGroupId
              : null);
      await expenseRepository.deleteExpense(
        event.expenseId,
        groupId: activeGroupId,
      );
      if (state is ExpenseLoaded) {
        final current = state as ExpenseLoaded;
        final updatedList =
            current.expenses.where((e) => e.id != event.expenseId).toList();
        emit(current.copyWith(expenses: updatedList));
      }
    } catch (e) {
      emit(ExpenseError('Gagal menghapus pengeluaran: ${e.toString()}'));
    }
  }

  @override
  Future<void> close() async {
    await _expensesSub?.cancel();
    return super.close();
  }
}
