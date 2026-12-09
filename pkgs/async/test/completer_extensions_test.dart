// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:async/async.dart';
import 'package:test/test.dart';

void main() {
  group('.completeOnce', () {
    test('completes an uncompleted completer and returns true', () async {
      var completer = Completer<int>();
      expect(completer.completeOnce(1), isTrue);
      expect(completer.isCompleted, isTrue);
      await expectLater(completer.future, completion(1));
    });

    test('completes a void completer with no argument', () async {
      var completer = Completer<void>();
      expect(completer.completeOnce(), isTrue);
      expect(completer.isCompleted, isTrue);
      await expectLater(completer.future, completes);
    });

    test('returns false when already completed with completeOnce', () async {
      var completer = Completer<int>();
      expect(completer.completeOnce(1), isTrue);
      expect(completer.completeOnce(2), isFalse);
      await expectLater(completer.future, completion(1));
    });

    test('returns false when already completed with complete', () async {
      var completer = Completer<int>()..complete(1);
      expect(completer.completeOnce(2), isFalse);
      await expectLater(completer.future, completion(1));
    });

    test('returns false when already completed with an error', () async {
      var completer = Completer<int>()..completeError('oh no');
      expect(completer.completeOnce(1), isFalse);
      await expectLater(completer.future, throwsA('oh no'));
    });

    test(
      'marks completed immediately when passed an uncompleted Future',
      () async {
        var completer = Completer<int>();
        var pending = Completer<int>();
        int? received;
        unawaited(
          completer.future.then((value) {
            received = value;
          }),
        );

        expect(completer.completeOnce(pending.future), isTrue);
        expect(completer.isCompleted, isTrue);

        await pumpEventQueue();
        expect(received, isNull);

        expect(completer.completeOnce(2), isFalse);
        expect(() => completer.complete(2), throwsStateError);

        pending.complete(1);
        await expectLater(completer.future, completion(1));
        expect(received, 1);
      },
    );

    test('works with Completer.sync', () async {
      var completer = Completer<int>.sync();
      int? received;
      unawaited(
        completer.future.then((value) {
          received = value;
        }),
      );

      expect(completer.completeOnce(1), isTrue);
      expect(received, 1);
      expect(completer.completeOnce(2), isFalse);
    });
  });

  group('.completeErrorOnce', () {
    test('completes an uncompleted completer with an error', () async {
      var completer = Completer<int>();
      expect(completer.completeErrorOnce('oh no'), isTrue);
      expect(completer.isCompleted, isTrue);
      await expectLater(completer.future, throwsA('oh no'));
    });

    test('forwards the stack trace', () async {
      var completer = Completer<int>();
      var trace = StackTrace.current;
      expect(completer.completeErrorOnce('oh no', trace), isTrue);

      await expectLater(
        completer.future.then<void>(
          (_) => fail('expected error'),
          onError: (Object error, StackTrace stackTrace) {
            expect(error, 'oh no');
            expect(stackTrace, trace);
          },
        ),
        completes,
      );
    });

    test(
      'returns false when already completed with completeErrorOnce',
      () async {
        var completer = Completer<int>();
        expect(completer.completeErrorOnce('first'), isTrue);
        expect(completer.completeErrorOnce('second'), isFalse);
        await expectLater(completer.future, throwsA('first'));
      },
    );

    test('returns false when already completed with a value', () async {
      var completer = Completer<int>()..complete(1);
      expect(completer.completeErrorOnce('oh no'), isFalse);
      await expectLater(completer.future, completion(1));
    });

    test(
      'returns false when already completed with an uncompleted Future',
      () async {
        var completer = Completer<int>();
        var pending = Completer<int>();
        expect(completer.completeOnce(pending.future), isTrue);
        expect(completer.isCompleted, isTrue);

        await pumpEventQueue();
        expect(completer.completeErrorOnce('oh no'), isFalse);

        pending.complete(1);
        await expectLater(completer.future, completion(1));
      },
    );

    test('works with Completer.sync', () async {
      var completer = Completer<int>.sync();
      Object? receivedError;
      unawaited(
        completer.future.catchError((Object error) {
          receivedError = error;
          return 0;
        }),
      );

      expect(completer.completeErrorOnce('oh no'), isTrue);
      expect(receivedError, 'oh no');
      expect(completer.completeErrorOnce('second'), isFalse);
    });
  });
}
