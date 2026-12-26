// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:crypto/src/digest_sink.dart';
import 'package:crypto/src/hash_sink.dart';
import 'package:test/test.dart';

class _SubViewHashSink extends HashSink {
  @override
  final Uint32List digest;

  _SubViewHashSink(Sink<Digest> sink, this.digest, {required super.endian})
      : super(sink, 16);

  @override
  void updateHash(Uint32List chunk) {}
}

void main() {
  test('HashSink respects digest offset and length when matching host endian',
      () {
    final backing = Uint32List.fromList([
      0x11223344,
      0x01020304,
      0x05060708,
      0x99aabbcc,
    ]);
    final view = backing.buffer.asUint32List(4, 2);

    final out = DigestSink();
    final sink = _SubViewHashSink(out, view, endian: Endian.host);
    sink.close();

    final expectedBytes = Uint8List(8);
    final bd = expectedBytes.buffer.asByteData();
    bd.setUint32(0, 0x01020304, Endian.host);
    bd.setUint32(4, 0x05060708, Endian.host);
    expect(out.value.bytes, equals(expectedBytes));
  });

  test('HashSink serializes digest using configured endianness', () {
    final words = Uint32List.fromList([0x01020304, 0x05060708]);

    final bigOut = DigestSink();
    _SubViewHashSink(bigOut, words, endian: Endian.big).close();
    expect(
      bigOut.value.bytes,
      equals([0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08]),
    );

    final littleOut = DigestSink();
    _SubViewHashSink(littleOut, words, endian: Endian.little).close();
    expect(
      littleOut.value.bytes,
      equals([0x04, 0x03, 0x02, 0x01, 0x08, 0x07, 0x06, 0x05]),
    );
  });
}
