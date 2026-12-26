import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../domain/entities/history_log.dart';
import '../../../domain/repositories/reminder_repository.dart';

class HistoryState extends Equatable {
  final List<HistoryLog> logs;
  final bool isLoading;

  const HistoryState({this.logs = const [], this.isLoading = false});

  /// How many entries of [status] happened in the last seven days.
  int weekCount(HistoryActionStatus status, DateTime now) {
    final from = DateTime(now.year, now.month, now.day - 6);
    return logs
        .where((l) => l.status == status && !l.actionAt.isBefore(from))
        .length;
  }

  @override
  List<Object?> get props => [logs, isLoading];
}

/// Reloaded by the listener in `app.dart` whenever [ReminderBloc] finishes a
/// change, so screens never need to refresh it themselves.
class HistoryCubit extends Cubit<HistoryState> {
  final ReminderRepository _repository;

  HistoryCubit(this._repository) : super(const HistoryState(isLoading: true));

  Future<void> loadHistory() async {
    final logs = await _repository.getHistoryLogs();
    if (!isClosed) emit(HistoryState(logs: logs));
  }

  Future<void> clearHistory() async {
    await _repository.clearHistoryLogs();
    emit(const HistoryState());
  }
}
