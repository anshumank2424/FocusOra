import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_session_notification_decoration.dart';

void main() {
  test('posts Simple first and keeps it when Big timer decoration throws',
      () async {
    var simplePosted = false;
    var decorationAttempted = false;
    Object? loggedError;

    final decorated = await postSimpleThenDecorate(
      postSimple: () async {
        simplePosted = true;
      },
      shouldDecorate: true,
      decorate: () async {
        expect(simplePosted, isTrue);
        decorationAttempted = true;
        throw StateError('RemoteViews unavailable');
      },
      onDecorationError: (error, _) {
        loggedError = error;
      },
    );

    expect(simplePosted, isTrue);
    expect(decorationAttempted, isTrue);
    expect(decorated, isFalse);
    expect(loggedError, isA<StateError>());
  });

  test('Simple style posts once and skips the decorator', () async {
    var simplePostCount = 0;
    var decorationAttempted = false;

    final decorated = await postSimpleThenDecorate(
      postSimple: () async {
        simplePostCount++;
      },
      shouldDecorate: false,
      decorate: () async {
        decorationAttempted = true;
      },
      onDecorationError: (error, stackTrace) {
        expect(error, isNotNull);
        expect(stackTrace, isA<StackTrace>());
      },
    );

    expect(simplePostCount, 1);
    expect(decorationAttempted, isFalse);
    expect(decorated, isFalse);
  });
}
