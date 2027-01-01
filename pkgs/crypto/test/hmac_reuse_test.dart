// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';

void main() {
  const hashes = {
    'md5': md5,
    'sha1': sha1,
    'sha224': sha224,
    'sha256': sha256,
    'sha384': sha384,
    'sha512': sha512,
    'sha512/224': sha512224,
    'sha512/256': sha512256,
  };

  List<int> bytes(int length, int seed) =>
      List<int>.generate(length, (i) => (i * 131 + seed) & 0xff);

  // The digest of a chunked conversion, which doesn't reuse any state.
  Digest chunked(Hmac hmac, List<int> data) {
    final digests = <Digest>[];
    hmac.startChunkedConversion(
      ChunkedConversionSink<Digest>.withCallback(digests.addAll),
    )
      ..add(data)
      ..close();
    return digests.single;
  }

  for (final MapEntry(key: name, value: hash) in hashes.entries) {
    group(name, () {
      // Shorter than a block, exactly a block and longer than a block, for
      // both block sizes.
      for (final keyLength in [0, 1, 20, 64, 65, 128, 129, 300]) {
        test('repeated convert with a $keyLength byte key', () {
          final key = bytes(keyLength, 7);
          final hmac = Hmac(hash, key);
          // Not in order of length, so that a longer message is followed by
          // a shorter one.
          for (final length in [
            3, 0, 300, 1, 55, 56, 64, 63, 119, 128, 111, 112, 127, 129, 0,
            240, //
          ]) {
            final data = bytes(length, length);
            expect(hmac.convert(data), chunked(Hmac(hash, key), data),
                reason: 'message of $length bytes');
          }
        });
      }

      test('a digest is not changed by later calls', () {
        final hmac = Hmac(hash, bytes(20, 1));
        final first = hmac.convert(bytes(10, 2));
        final expected = first.toString();
        hmac.convert(bytes(200, 3));
        hmac.convert(bytes(10, 4));
        expect(first.toString(), expected);
        expect(hmac.convert(bytes(10, 2)), first);
      });

      test('convert and chunked conversions can be mixed', () {
        final key = bytes(20, 1);
        final data = bytes(150, 2);
        final hmac = Hmac(hash, key);
        final expected = chunked(Hmac(hash, key), data);

        final digests = <Digest>[];
        final sink = hmac.startChunkedConversion(
          ChunkedConversionSink<Digest>.withCallback(digests.addAll),
        );
        sink.add(data.sublist(0, 70));
        expect(hmac.convert(data), expected);
        expect(hmac.convert(bytes(5, 3)), isNot(expected));
        sink.add(data.sublist(70));
        sink.close();
        expect(digests, [expected]);
        expect(hmac.convert(data), expected);
      });

      test('convert can be called while the input is read', () {
        final key = bytes(20, 1);
        final data = bytes(150, 2);
        final other = bytes(90, 3);
        final hmac = Hmac(hash, key);

        Digest? nested;
        final input = _CallbackList(data, () {
          nested ??= hmac.convert(other);
        });
        expect(hmac.convert(input), chunked(Hmac(hash, key), data));
        expect(nested, chunked(Hmac(hash, key), other));
        expect(hmac.convert(other), nested);
      });

      test('convert works after the input failed to be read', () {
        final key = bytes(20, 1);
        final data = bytes(150, 2);
        final hmac = Hmac(hash, key);

        expect(hmac.convert(data), chunked(Hmac(hash, key), data));
        final input = _CallbackList(data, () => throw StateError('no input'));
        expect(() => hmac.convert(input), throwsStateError);
        expect(hmac.convert(data), chunked(Hmac(hash, key), data));
      });
    });
  }

  test('a hash with sinks of its own is supported', () {
    final key = bytes(20, 1);
    final hmac = Hmac(const _WrappedHash(sha256), key);
    for (final length in [10, 0, 200, 10]) {
      final data = bytes(length, length);
      expect(hmac.convert(data), Hmac(sha256, key).convert(data));
    }
  });
}

/// A list that calls [_onRead] whenever an element is read.
final class _CallbackList extends ListBase<int> {
  final List<int> _values;
  final void Function() _onRead;

  _CallbackList(this._values, this._onRead);

  @override
  int get length => _values.length;

  @override
  set length(int value) => throw UnsupportedError('fixed length');

  @override
  int operator [](int index) {
    _onRead();
    return _values[index];
  }

  @override
  void operator []=(int index, int value) => _values[index] = value;
}

/// A hash whose sinks are not the sinks of this package.
final class _WrappedHash extends Hash {
  final Hash _hash;

  const _WrappedHash(this._hash);

  @override
  int get blockSize => _hash.blockSize;

  @override
  ByteConversionSink startChunkedConversion(Sink<Digest> sink) =>
      _WrappedSink(_hash.startChunkedConversion(sink));
}

final class _WrappedSink extends ByteConversionSink {
  final ByteConversionSink _sink;

  _WrappedSink(this._sink);

  @override
  void add(List<int> chunk) => _sink.add(chunk);

  @override
  void close() => _sink.close();
}
