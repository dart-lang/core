// Copyright (c) 2012, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';
import 'dart:typed_data';

import 'digest.dart';
import 'digest_sink.dart';
import 'hash.dart';
import 'hash_sink.dart';

/// An implementation of [keyed-hash method authentication codes][rfc].
///
/// [rfc]: https://tools.ietf.org/html/rfc2104
///
/// HMAC allows messages to be cryptographically authenticated using any
/// iterated cryptographic hash function.
class Hmac extends Converter<List<int>, Digest> {
  /// The hash function used to compute the authentication digest.
  final Hash _hash;

  /// The secret key shared by the sender and the receiver.
  final Uint8List _key;

  /// Whether [convert] was called before.
  bool _hasConverted = false;

  /// The sinks that [convert] reuses, created by the second call.
  ///
  /// An [Hmac] is often used for a single message, which is not worth saving
  /// any state for.
  _KeyedSinks? _keyedSinks;

  /// Whether [_keyedSinks] can't be created for [_hash].
  bool _hasNoKeyedSinks = false;

  /// Whether [convert] is running, and so is using [_keyedSinks].
  bool _isConverting = false;

  /// Create an [Hmac] object from a [Hash] and a binary key.
  ///
  /// The key should be a secret shared between the sender and receiver of the
  /// message.
  Hmac(Hash hash, List<int> key)
      : _hash = hash,
        _key = Uint8List(hash.blockSize) {
    // Hash the key if it's longer than the block size of the hash.
    final keyBytes =
        key.length > _hash.blockSize ? _hash.convert(key).bytes : key;

    // If [key] is shorter than the block size, the rest of [_key] will be
    // 0-padded.
    _key.setRange(0, keyBytes.length, keyBytes);
  }

  @override
  Digest convert(List<int> input) {
    if (!_hasConverted) {
      _hasConverted = true;
    } else if (!_isConverting && !_hasNoKeyedSinks) {
      // Reading [input] may run code that calls [convert] again, hence the
      // check of [_isConverting].
      final keyedSinks = _keyedSinks ??= _KeyedSinks.tryCreate(_hash, _key);
      if (keyedSinks == null) {
        _hasNoKeyedSinks = true;
      } else {
        _isConverting = true;
        try {
          return Digest(keyedSinks.convert(input));
        } finally {
          _isConverting = false;
        }
      }
    }

    var innerSink = DigestSink();
    var outerSink = startChunkedConversion(innerSink);
    outerSink.add(input);
    outerSink.close();
    return innerSink.value;
  }

  @override
  ByteConversionSink startChunkedConversion(Sink<Digest> sink) =>
      _HmacSink(sink, _hash, _key);
}

/// The inner and the outer hash computation of an [Hmac], which start again
/// from the state after the padded key for every message.
///
/// The key takes one block in both, so starting from that state leaves two
/// blocks to hash for a short message instead of four, and nothing is
/// allocated but the digests.
class _KeyedSinks {
  final HashSink _innerSink;
  final HashSink _outerSink;

  /// The state of [_innerSink] after the inner padding.
  final HashSinkState _innerKeyed;

  /// The state of [_outerSink] after the outer padding.
  final HashSinkState _outerKeyed;

  _KeyedSinks._(this._innerSink, this._outerSink)
      : _innerKeyed = _innerSink.saveState(),
        _outerKeyed = _outerSink.saveState();

  /// Returns `null` if the sinks of [hash] can't save and restore their state.
  static _KeyedSinks? tryCreate(Hash hash, Uint8List key) {
    final innerSink = hash.startChunkedConversion(DigestSink());
    final outerSink = hash.startChunkedConversion(DigestSink());
    if (innerSink is! HashSink || innerSink.state == null) return null;
    if (outerSink is! HashSink || outerSink.state == null) return null;

    final padding = Uint8List(key.length);
    for (var i = 0; i < padding.length; i++) {
      padding[i] = 0x36 ^ key[i];
    }
    innerSink.add(padding);
    for (var i = 0; i < padding.length; i++) {
      padding[i] = 0x5c ^ key[i];
    }
    outerSink.add(padding);
    return _KeyedSinks._(innerSink, outerSink);
  }

  Uint8List convert(List<int> input) {
    _innerSink
      ..restoreState(_innerKeyed)
      ..add(input);
    _outerSink
      ..restoreState(_outerKeyed)
      ..add(_innerSink.finish());
    return _outerSink.finish();
  }
}

/// The concrete implementation of the HMAC algorithm.
class _HmacSink extends ByteConversionSink {
  /// The sink for the outer hash computation.
  final ByteConversionSink _outerSink;

  /// The sink that [_innerSink]'s result will be added to when it's available.
  final _innerResultSink = DigestSink();

  /// The sink for the inner hash computation.
  late final ByteConversionSink _innerSink;

  /// Whether [close] has been called.
  bool _isClosed = false;

  _HmacSink(Sink<Digest> sink, Hash hash, List<int> key)
      : _outerSink = hash.startChunkedConversion(sink) {
    _innerSink = hash.startChunkedConversion(_innerResultSink);

    // Compute outer padding.
    var padding = Uint8List(key.length);
    for (var i = 0; i < padding.length; i++) {
      padding[i] = 0x5c ^ key[i];
    }
    _outerSink.add(padding);

    // Compute inner padding.
    for (var i = 0; i < padding.length; i++) {
      padding[i] = 0x36 ^ key[i];
    }
    _innerSink.add(padding);
  }

  @override
  void add(List<int> data) {
    if (_isClosed) throw StateError('HMAC is closed');
    _innerSink.add(data);
  }

  @override
  void addSlice(List<int> data, int start, int end, bool isLast) {
    if (_isClosed) throw StateError('HMAC is closed');
    _innerSink.addSlice(data, start, end, false);
    if (isLast) close();
  }

  @override
  void close() {
    if (_isClosed) return;
    _isClosed = true;

    _innerSink.close();
    _outerSink.add(_innerResultSink.value.bytes);
    _outerSink.close();
  }
}
