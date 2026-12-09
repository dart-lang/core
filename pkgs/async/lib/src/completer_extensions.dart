// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

/// Utility extensions on [Completer].
extension CompleterExtensions<T> on Completer<T> {
  /// Completes [future] with [value] if this completer is not already
  /// completed.
  ///
  /// Returns `true` if this call completed the completer, or `false` if
  /// [isCompleted] was already `true`.
  ///
  /// The completer is marked as completed immediately when this method is
  /// called, even if [value] is a [Future] that has not yet completed. Calling
  /// `completeOnce(someFuture)` followed by `completeOnce(otherValue)` returns
  /// `false` on the second call even if `someFuture` has not completed and no
  /// listeners on [future] have received a value yet.
  bool completeOnce([FutureOr<T>? value]) {
    if (isCompleted) return false;
    complete(value);
    return true;
  }

  /// Completes [future] with [error] and optional [stackTrace] if this
  /// completer is not already completed.
  ///
  /// Returns `true` if this call completed the completer, or `false` if
  /// [isCompleted] was already `true`.
  ///
  /// If this completer was previously completed with a [Future] via [complete]
  /// or [completeOnce], [isCompleted] is immediately `true` and this method
  /// returns `false` even if that future has not yet completed.
  bool completeErrorOnce(Object error, [StackTrace? stackTrace]) {
    if (isCompleted) return false;
    completeError(error, stackTrace);
    return true;
  }
}
