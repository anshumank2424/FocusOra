import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/focusora_app.dart';
import 'features/focus/application/focus_session_controller.dart';
import 'features/focus/application/focus_journey_controller.dart';
import 'features/focus/application/focus_session_notification_service.dart';
import 'features/focus/data/flutter_local_focus_session_notification_service.dart';
import 'features/focus/data/sqlite_focus_session_repository.dart';
import 'features/focus/domain/focus_session_models.dart';
import 'features/focus/domain/focus_session_repository.dart';
import 'features/tasks/domain/focus_task_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var onboardingComplete = false;
  try {
    final preferences = await SharedPreferences.getInstance();
    onboardingComplete =
        preferences.getBool('focusora_onboarding_complete_v1') ?? false;
  } catch (error, stackTrace) {
    debugPrint('FocusOra onboarding preference could not be read: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  final memoryRepository = InMemoryFocusSessionRepository();
  FocusSessionRepository repository = memoryRepository;
  FocusTaskRepository taskRepository = memoryRepository;
  FocusSessionSnapshot? activeSnapshot;
  String? activeJourneySnapshotJson;
  String? storageWarning;
  SqliteFocusSessionRepository? sqliteRepository;

  try {
    sqliteRepository = await SqliteFocusSessionRepository.open();
    repository = sqliteRepository;
    taskRepository = sqliteRepository;
    activeSnapshot = await repository.getActiveSnapshot();
    activeJourneySnapshotJson =
        await sqliteRepository.getActiveJourneySnapshotJson();
  } catch (error, stackTrace) {
    debugPrint('FocusOra local database could not be opened: $error');
    debugPrintStack(stackTrace: stackTrace);
    // An opened sqflite handle may also be in use by a notification engine.
    // Never close a process-shared handle on this startup fallback path.
    repository = memoryRepository;
    taskRepository = memoryRepository;
    activeSnapshot = null;
    activeJourneySnapshotJson = null;
    storageWarning =
        'Local storage is unavailable. Session history and task plans will only remain until the app closes.';
  }

  final notificationService = FlutterLocalFocusSessionNotificationService();
  try {
    await notificationService.initialize();
  } catch (error, stackTrace) {
    debugPrint('FocusOra notifications could not be initialized: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(
    ProviderScope(
      overrides: [
        focusSessionRepositoryProvider.overrideWithValue(repository),
        focusTaskRepositoryProvider.overrideWithValue(taskRepository),
        initialFocusSessionSnapshotProvider.overrideWithValue(activeSnapshot),
        initialFocusJourneySnapshotJsonProvider.overrideWithValue(
          activeJourneySnapshotJson,
        ),
        storageWarningProvider.overrideWithValue(storageWarning),
        focusSessionNotificationServiceProvider.overrideWithValue(notificationService),
      ],
      child: FocusSessionNotificationCoordinator(
        child: FocusOraApp(
          initialLocation: onboardingComplete ? '/home' : '/onboarding',
        ),
      ),
    ),
  );
}
