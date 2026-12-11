import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../focus/domain/focus_session_repository.dart';
import '../domain/focus_analytics.dart';

final focusAnalyticsProvider =
    FutureProvider.autoDispose<FocusAnalyticsSummary>((ref) async {
  // Completion invalidates this lightweight dependency, refreshing the full-history query.
  ref.watch(recentFocusSessionsProvider);

  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final repository = ref.watch(focusSessionRepositoryProvider);

  // The analytics calculator needs all history for lifetime XP and best streak.
  // Calendar boundaries are built in local time first, then converted to UTC.
  final records = await repository.getSessionsBetween(
    startUtc: DateTime(2000, 1, 1).toUtc(),
    endUtc: tomorrow.toUtc(),
  );

  return FocusAnalyticsCalculator.calculate(records, now: now);
});
