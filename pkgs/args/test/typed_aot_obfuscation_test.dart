// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

void main() {
  test(
    'Arg.oneOf and Arg.manyOf preserve enum CLI names under AOT obfuscation',
    () async {
      if (Platform.version.contains('ia32')) {
        markTestSkipped('AOT compilation is unsupported on ia32.');
        return;
      }

      final packageConfigUri = await Isolate.packageConfig;
      if (packageConfigUri == null) {
        markTestSkipped('Isolate.packageConfig is unavailable.');
        return;
      }

      final binDir = File(Platform.resolvedExecutable).parent;
      if (!_hasGenSnapshot(binDir)) {
        markTestSkipped('gen_snapshot not found alongside Dart SDK binary.');
        return;
      }

      final dartExe = _resolveDartExecutable(binDir);
      final tempDir =
          await Directory.systemTemp.createTemp('args_typed_aot_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final sep = Platform.pathSeparator;
      final probeFile = File('${tempDir.path}${sep}probe.dart');
      final exeName = Platform.isWindows ? 'probe.exe' : 'probe';
      final exePath = '${tempDir.path}$sep$exeName';

      await probeFile.writeAsString(_probeSource);

      final compileResult = await Process.run(
        dartExe,
        [
          'compile',
          'exe',
          '--packages=${packageConfigUri.toFilePath()}',
          '--extra-gen-snapshot-options=--obfuscate',
          probeFile.path,
          '-o',
          exePath,
        ],
      );

      if (compileResult.exitCode != 0) {
        final stderrText = compileResult.stderr.toString();
        if (stderrText.contains('extra-gen-snapshot-options') &&
            stderrText.contains('Could not find an option')) {
          markTestSkipped(
            '--extra-gen-snapshot-options is unavailable in this Dart SDK.',
          );
          return;
        }
        fail(
          'dart compile exe failed (exit ${compileResult.exitCode}):\n'
          'STDOUT:\n${compileResult.stdout}\n'
          'STDERR:\n$stderrText',
        );
      }

      final runResult = await Process.run(exePath, const []);
      expect(
        runResult.exitCode,
        0,
        reason: 'Obfuscated AOT probe failed:\n'
            'STDOUT:\n${runResult.stdout}\n'
            'STDERR:\n${runResult.stderr}',
      );
      expect(
        runResult.stdout.toString(),
        contains('OK: obfuscated runtimeType='),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

String _resolveDartExecutable(Directory binDir) {
  final sep = Platform.pathSeparator;
  final candidate =
      File('${binDir.path}$sep${Platform.isWindows ? 'dart.exe' : 'dart'}');
  if (candidate.existsSync()) return candidate.path;
  return Platform.resolvedExecutable;
}

bool _hasGenSnapshot(Directory binDir) {
  final sep = Platform.pathSeparator;
  final name = Platform.isWindows ? 'gen_snapshot.exe' : 'gen_snapshot';
  return File('${binDir.path}${sep}utils$sep$name').existsSync() ||
      File('${binDir.path}$sep$name').existsSync();
}

const _probeSource = r'''
import 'package:args/args.dart';
import 'package:args/typed.dart';

enum BuildMode { debug, profile, release }

enum Strategy implements CliEnum {
  fastPath('fast-path', 'Fast mode.'),
  safePath('safe-path', 'Safe mode.');

  const Strategy(this.cliName, this.helpText);

  @override
  final String cliName;

  @override
  final String helpText;
}

enum Lang { en, fr }

enum EdgeEnum { name, other }

void _expect(bool condition, String message) {
  if (!condition) throw StateError('Assertion failed: $message');
}

void _expectParserThrows(ArgParser parser, List<String> args, String label) {
  try {
    parser.parse(args);
  } on ArgParserException {
    return;
  }
  throw StateError('Expected ArgParserException for $label ($args)');
}

void main() {
  // 1. Obfuscation canary: class symbol names must be obfuscated.
  final modeType = BuildMode.debug.runtimeType.toString();
  _expect(
    modeType != 'BuildMode',
    'Expected obfuscated runtimeType, got "$modeType"',
  );

  // 2. Plain enum + withDefault.
  final modeOption = Arg.oneOf(
    'mode',
    BuildMode.values,
    help: 'Target build mode.',
  ).withDefault(BuildMode.release);

  // 3. CliEnum + auto allowedHelp.
  _expect(
    Strategy.values is List<CliEnum>,
    'Strategy.values should satisfy List<CliEnum>',
  );
  final strategyOption = Arg.oneOf(
    'strategy',
    Strategy.values,
    help: 'Execution strategy.',
  );

  // 4. Custom nameMapper.
  final langOption = Arg.oneOf(
    'lang',
    Lang.values,
    nameMapper: (lang) => lang == Lang.en ? 'english' : 'french',
    help: 'Output language.',
  ).withDefault(Lang.en);

  // 5. Enum with a value named `name`.
  final edgeOption = Arg.oneOf(
    'edge',
    EdgeEnum.values,
    help: 'Edge enum.',
  );

  // 6. Multi-value enum via manyOf.
  final modesOption = Arg.manyOf(
    'modes',
    BuildMode.values,
    help: 'Target build modes.',
  ).withDefault([BuildMode.debug, BuildMode.release]);

  final parser = ArgParser()
    ..addArgs([modeOption, strategyOption, langOption, edgeOption, modesOption]);

  // Verify option metadata & usage.
  _expect(
    parser.options['mode']!.allowed!.join(',') == 'debug,profile,release',
    'Unexpected mode allowed: ${parser.options['mode']!.allowed}',
  );
  _expect(
    parser.options['mode']!.defaultsTo == 'release',
    'Unexpected mode default: ${parser.options['mode']!.defaultsTo}',
  );
  _expect(
    parser.options['strategy']!.allowed!.join(',') == 'fast-path,safe-path',
    'Unexpected strategy allowed: ${parser.options['strategy']!.allowed}',
  );
  final allowedHelp = parser.options['strategy']!.allowedHelp!;
  _expect(
    allowedHelp['fast-path'] == 'Fast mode.' &&
        allowedHelp['safe-path'] == 'Safe mode.',
    'Unexpected strategy allowedHelp: $allowedHelp',
  );
  _expect(
    parser.options['lang']!.defaultsTo == 'english',
    'Unexpected lang default: ${parser.options['lang']!.defaultsTo}',
  );

  final usage = parser.usage;
  _expect(usage.contains('release (default)'), 'Usage missing mode default');
  _expect(usage.contains('fast-path'), 'Usage missing CliEnum cliName');
  _expect(usage.contains('Fast mode.'), 'Usage missing CliEnum helpText');
  _expect(usage.contains('english (default)'), 'Usage missing lang default');

  // Verify default and parsed reads.
  final defaults = parser.parse(const []);
  _expect(modeOption.value(defaults) == BuildMode.release, 'mode default');
  _expect(strategyOption.value(defaults) == null, 'strategy default');
  _expect(langOption.value(defaults) == Lang.en, 'lang default');
  _expect(edgeOption.value(defaults) == null, 'edge default');
  _expect(
    modesOption.value(defaults).join(',') ==
        '${BuildMode.debug},${BuildMode.release}',
    'modes default',
  );

  final parsed = parser.parse(const [
    '--mode=debug',
    '--strategy=safe-path',
    '--lang=french',
    '--edge=name',
    '--modes=profile,debug',
  ]);
  _expect(modeOption.value(parsed) == BuildMode.debug, 'mode parsed');
  _expect(strategyOption.value(parsed) == Strategy.safePath, 'strategy parsed');
  _expect(langOption.value(parsed) == Lang.fr, 'lang parsed');
  _expect(edgeOption.value(parsed) == EdgeEnum.name, 'edge=name parsed');
  _expect(
    modesOption.value(parsed).join(',') ==
        '${BuildMode.profile},${BuildMode.debug}',
    'modes parsed',
  );

  final parsedOther = parser.parse(const ['--edge=other']);
  _expect(edgeOption.value(parsedOther) == EdgeEnum.other, 'edge=other parsed');

  // Verify invalid values & unmapped raw enum names are rejected.
  _expectParserThrows(parser, const ['--mode=unknown'], 'unknown mode');
  _expectParserThrows(parser, const ['--strategy=safePath'], 'raw CliEnum name');
  _expectParserThrows(parser, const ['--lang=fr'], 'unmapped nameMapper name');
  _expectParserThrows(parser, const ['--edge=missing'], 'unknown edge');

  print('OK: obfuscated runtimeType=$modeType');
}
''';
