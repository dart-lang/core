// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// A single-parser CLI that exercises every `Arg` factory kind in
/// `package:args/typed.dart` with a plain [ArgParser] (no `CommandRunner`).
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:args/typed.dart';

/// A [CliEnum]: `allowed` and `allowedHelp` are derived from [cliName] and
/// [helpText].
enum Style implements CliEnum {
  plain('plain', 'No decoration.'),
  shout('shout', 'UPPERCASE, with enthusiasm.'),
  boxed('boxed', 'Draw an ASCII box around each line.');

  const Style(this.cliName, this.helpText);

  @override
  final String cliName;

  @override
  final String helpText;
}

/// A plain enum, mapped to CLI names with `nameMapper`.
enum Channel { stdout, stderr }

final helpFlag = Arg.flag(
  'help',
  abbr: 'h',
  negatable: false,
  help: 'Print this usage information.',
);

// bool? (tri-state flag: --color, --no-color, or null when omitted)
final colorFlag = Arg.flag(
  'color',
  help: 'Force ANSI color on or off. Auto-detected when omitted.',
).nullable();

final nameOption = Arg.string(
  'name',
  abbr: 'n',
  help: 'Who to greet.',
).required();

final greetingOption = Arg.string(
  'greeting',
  abbr: 'g',
  help: 'The greeting word to use.',
).withDefault('Hello');

final timesOption = Arg.integer(
  'times',
  abbr: 't',
  help: 'How many times to print the greeting.',
).withDefault(1);

final styleOption = Arg.oneOf(
  'style',
  Style.values,
  abbr: 's',
  help: 'How to decorate the greeting.',
).withDefault(Style.plain);

final channelsOption = Arg.manyOf(
  'channel',
  Channel.values,
  nameMapper: (channel) => channel == Channel.stdout ? 'out' : 'err',
  help: 'Output streams to write to.',
).withDefault(const [Channel.stdout]);

final tagOption = Arg.multi(
  'tag',
  valueHelp: 'TAG',
  help: 'Tags appended to the greeting. Repeat or comma-separate.',
).convertEach((tag) => '#$tag');

void main(List<String> args) {
  final parser = ArgParser()
    ..addArgs([
      helpFlag,
      nameOption,
      greetingOption,
      timesOption,
      styleOption,
      channelsOption,
      tagOption,
      colorFlag,
    ]);

  final ArgResults results;
  try {
    results = parser.parse(args);
  } on ArgParserException catch (e) {
    stderr
      ..writeln(e.message)
      ..writeln()
      ..writeln(parser.usage);
    exitCode = 64;
    return;
  }

  if (helpFlag.value(results)) {
    print('Usage: dart run greet.dart --name=<name> [options]\n');
    print(parser.usage);
    return;
  }

  final name = nameOption.value(results);
  final greeting = greetingOption.value(results);
  final times = timesOption.value(results);
  final style = styleOption.value(results);
  final channels = channelsOption.value(results);
  final tags = tagOption.value(results);
  final color = colorFlag.value(results);

  var line = '$greeting, $name!';
  if (tags.isNotEmpty) line = '$line ${tags.join(' ')}';
  final lines = switch (style) {
    Style.plain => [line],
    Style.shout => ['${line.toUpperCase()}!!'],
    Style.boxed => [
        '+${'-' * (line.length + 2)}+',
        '| $line |',
        '+${'-' * (line.length + 2)}+',
      ],
  };

  for (final channel in channels) {
    final sink = channel == Channel.stdout ? stdout : stderr;
    final useColor = color ?? sink.supportsAnsiEscapes;
    for (var i = 0; i < times; i++) {
      for (final l in lines) {
        sink.writeln(useColor ? '\x1B[36m$l\x1B[0m' : l);
      }
    }
  }
}
