import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../focus/domain/focus_session_repository.dart';
import '../domain/focus_analytics.dart';

final focusAnalyticsProvider =
    FutureProvider.autoDispose<FocusAnalyticsSummary>((ref) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final weekStart = DateTime(
    today.year,
    today.month,
    today.day - today.weekday + 1,
  );
  final nextWeekStart = DateTime(
    weekStart.year,
    weekStart.month,
    weekStart.day + 7,
  );

  final repository = ref.watch(focusSessionRepositoryProvider);
  final records = await repository.getSessionsBetween(
    startUtc: weekStart.toUtc(),
    endUtc: nextWeekStart.toUtc(),
  );

  return FocusAnalyticsCalculator.calculate(records, now: now);
});
