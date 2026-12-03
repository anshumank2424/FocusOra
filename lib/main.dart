import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/focusora_app.dart';
import 'features/focus/application/focus_session_controller.dart';
import 'features/focus/data/sqlite_focus_session_repository.dart';
import 'features/focus/domain/focus_session_models.dart';
import 'features/focus/domain/focus_session_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FocusSessionRepository repository = InMemoryFocusSessionRepository();
  FocusSessionSnapshot? activeSnapshot;
  String? storageWarning;
  SqliteFocusSessionRepository? sqliteRepository;

  try {
    sqliteRepository = await SqliteFocusSessionRepository.open();
    repository = sqliteRepository;
    activeSnapshot = await repository.getActiveSnapshot();
  } catch (error, stackTrace) {
    debugPrint('FocusOra local database could not be opened: $error');
    debugPrintStack(stackTrace: stackTrace);
    try {
      await sqliteRepository?.close();
    } catch (_) {
      // The database may not have finished opening.
    }
    repository = InMemoryFocusSessionRepository();
    activeSnapshot = null;
    storageWarning =
        'Local session storage is unavailable. Session history will not be saved until storage works again.';
  }

  runApp(
    ProviderScope(
      overrides: [
        focusSessionRepositoryProvider.overrideWithValue(repository),
        initialFocusSessionSnapshotProvider.overrideWithValue(activeSnapshot),
        storageWarningProvider.overrideWithValue(storageWarning),
      ],
      child: const FocusOraApp(),
    ),
  );
}
