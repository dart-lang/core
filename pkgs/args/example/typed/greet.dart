// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// A single-parser CLI that exercises every `Arg` kind in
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
enum Lang { en, es, fr }

String _langName(Lang lang) => switch (lang) {
      Lang.en => 'english',
      Lang.es => 'spanish',
      Lang.fr => 'french',
    };

// bool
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

// String (mandatory, so non-nullable)
final nameOption = Arg.string(
  'name',
  abbr: 'n',
  help: 'Who to greet.',
).required();

// String
final greetingOption = Arg.string(
  'greeting',
  abbr: 'g',
  help: 'The greeting to use. Ignored when --lang is passed.',
).withDefault('Hello');

// int
final timesOption = Arg.integer(
  'times',
  abbr: 't',
  help: 'How many times to print the greeting.',
).withDefault(1);

// int? converted to String? (the padding itself)
final indentOption = Arg.integer(
  'indent',
  valueHelp: 'COLUMNS',
  help: 'Indent output by this many columns.',
).convert((columns) => ' ' * columns);

// Style
final styleOption = Arg.oneOf(
  'style',
  Style.values,
  abbr: 's',
  help: 'How to decorate the greeting.',
).withDefault(Style.plain);

// Lang?
final langOption = Arg.oneOf(
  'lang',
  Lang.values,
  nameMapper: _langName,
  help: 'Greet in this language instead of using --greeting.',
);

// List<String>, with each element converted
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
      langOption,
      timesOption,
      indentOption,
      styleOption,
      tagOption,
      colorFlag,
    ]);

  if (args.contains('-h') || args.contains('--help')) {
    print('Usage: dart run greet.dart --name=<name> [options]\n');
    print(parser.usage);
    return;
  }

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

  final name = nameOption.value(results); // String
  final greeting = greetingOption.value(results); // String
  final lang = langOption.value(results); // Lang?
  final times = timesOption.value(results); // int
  final indent = indentOption.value(results); // String?
  final style = styleOption.value(results); // Style
  final tags = tagOption.value(results); // List<String>
  final color = colorFlag.value(results); // bool?

  final word = switch (lang) {
    Lang.en => 'Hello',
    Lang.es => 'Hola',
    Lang.fr => 'Bonjour',
    null => greeting,
  };
  if (lang != null && greetingOption.wasParsed(results)) {
    stderr.writeln('Note: --greeting is ignored because --lang was passed.');
  }

  var line = '$word, $name!';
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

  final useColor = color ?? stdout.supportsAnsiEscapes;
  final pad = indent ?? '';
  for (var i = 0; i < times; i++) {
    for (final l in lines) {
      print(useColor ? '$pad\x1B[36m$l\x1B[0m' : '$pad$l');
    }
  }
}
