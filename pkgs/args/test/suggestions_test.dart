// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:args/args.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  group('unknown long option', () {
    test('suggests a similar option name', () {
      var parser = ArgParser()..addOption('platform');
      throwsArgParserException(
          parser,
          ['--platfrom', 'vm'],
          'Could not find an option named "--platfrom". '
              'Did you mean "--platform"?',
          [],
          '--platfrom');
    });

    test('suggests a similar option name when a value is attached', () {
      var parser = ArgParser()..addOption('platform');
      throwsArgParserException(
          parser,
          ['--platfom=vm'],
          'Could not find an option named "--platfom". '
              'Did you mean "--platform"?',
          [],
          '--platfom');
    });

    test('suggests a similar alias', () {
      var parser = ArgParser()..addOption('output', aliases: ['out-dir']);
      throwsArgParserException(
          parser,
          ['--outdir'],
          'Could not find an option named "--outdir". '
              'Did you mean "--out-dir"?',
          [],
          '--outdir');
    });

    test('suggests the negated form of a negatable flag', () {
      var parser = ArgParser()..addFlag('verbose');
      throwsArgParserException(
          parser,
          ['--no-verbos'],
          'Could not find an option named "--no-verbos". '
              'Did you mean "--no-verbose"?',
          [],
          '--no-verbos');
    });

    test('does not suggest the negated form of a non-negatable flag', () {
      var parser = ArgParser()..addFlag('verbose', negatable: false);
      throwsArgParserException(parser, ['--no-verbos'],
          'Could not find an option named "--no-verbos".', [], '--no-verbos');
    });

    test('does not suggest hidden options', () {
      var parser = ArgParser()..addOption('platform', hide: true);
      throwsArgParserException(parser, ['--platfrom'],
          'Could not find an option named "--platfrom".', [], '--platfrom');
    });

    test('does not suggest options that are too different', () {
      var parser = ArgParser()..addOption('platform');
      throwsArgParserException(parser, ['--verbose'],
          'Could not find an option named "--verbose".', [], '--verbose');
    });

    test('lists several matches, closest first', () {
      var parser = ArgParser()
        ..addFlag('verbose')
        ..addFlag('verb');
      throwsArgParserException(
          parser,
          ['--verbo'],
          'Could not find an option named "--verbo". '
              'Did you mean one of these: "--verb", "--verbose"?',
          [],
          '--verbo');
    });

    test('suggests options from the command and its parents', () {
      var parser = ArgParser()..addFlag('verbose');
      parser.addCommand('build').addOption('target');
      throwsArgParserException(
          parser,
          ['build', '--verbos'],
          'Could not find an option named "--verbos". '
              'Did you mean "--verbose"?',
          ['build'],
          '--verbos');
      throwsArgParserException(
          parser,
          ['build', '--taget'],
          'Could not find an option named "--taget". '
              'Did you mean "--target"?',
          ['build'],
          '--taget');
    });

    test('does not suggest for single-character short flags', () {
      var parser = ArgParser()
        ..addFlag('verbose', abbr: 'v')
        ..addFlag('quiet', abbr: 'q');
      throwsArgParserException(
          parser, ['-x'], 'Could not find an option or flag "-x".', [], '-x');
      throwsArgParserException(parser, ['-vx'],
          'Could not find an option with short name "-x".', [], '-x');
    });
  });

  group('value not in allowed', () {
    test('suggests a similar allowed value', () {
      var parser = ArgParser()
        ..addOption('reporter',
            allowed: ['compact', 'expanded', 'failures-only']);
      throwsArgParserException(
          parser,
          ['--reporter=failure-only'],
          '"failure-only" is not an allowed value for option "--reporter". '
              'Did you mean "failures-only"?',
          [],
          '--reporter');
    });

    test('suggests for each value of a multi-option', () {
      var parser = ArgParser()
        ..addMultiOption('mode', allowed: ['debug', 'release']);
      throwsArgParserException(
          parser,
          ['--mode=debug,relase'],
          '"relase" is not an allowed value for option "--mode". '
              'Did you mean "release"?',
          [],
          '--mode');
    });

    test('does not suggest values that are too different', () {
      var parser = ArgParser()
        ..addOption('mode', allowed: ['debug', 'release']);
      throwsArgParserException(
          parser,
          ['--mode', 'profile'],
          '"profile" is not an allowed value for option "--mode".',
          [],
          '--mode');
    });

    test('does not suggest a value that replaces the whole input', () {
      var parser = ArgParser()..addOption('first', allowed: ['a', 'b']);
      throwsArgParserException(parser, ['--first', 'c'],
          '"c" is not an allowed value for option "--first".', [], '--first');
    });
  });
}
