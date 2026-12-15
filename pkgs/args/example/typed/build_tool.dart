// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// A `CommandRunner` CLI exercising concrete [ArgBundle] composition, diamond
/// bundle registration, global vs. command results, and `valueOrDefault`.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:args/typed.dart';

enum BuildMode { debug, profile, release }

final verboseFlag = Arg.flag(
  'verbose',
  abbr: 'v',
  negatable: false,
  help: 'Enable verbose logging.',
);

final targetOption = Arg.string(
  'target',
  abbr: 't',
  valueHelp: 'FILE',
  help: 'Main entry-point file.',
).withDefault('lib/main.dart');

final modeOption = Arg.oneOf(
  'mode',
  BuildMode.values,
  abbr: 'm',
  help: 'Target build mode.',
).withDefault(BuildMode.release);

final jobsOption = Arg.integer(
  'jobs',
  abbr: 'j',
  help: 'Maximum concurrent build tasks.',
);

final timeoutOption = Arg.integer(
  'timeout',
  valueHelp: 'SECONDS',
  help: 'Build timeout.',
)
    .convert((seconds) => Duration(seconds: seconds))
    .withDefault(const Duration(seconds: 60), defaultHelp: '60');

final dartDefinesOption = Arg.multi(
  'dart-define',
  abbr: 'D',
  valueHelp: 'KEY=VALUE',
  splitCommas: false,
  help: 'Key-value pairs passed as constants to Dart.',
).convertEach((define) {
  final index = define.indexOf('=');
  if (index < 1) throw const FormatException('Expected KEY=VALUE.');
  return MapEntry(define.substring(0, index), define.substring(index + 1));
});

final deviceOption = Arg.string(
  'device',
  abbr: 'd',
  valueHelp: 'ID',
  help: 'Device to run on.',
);

// --- Bundles -----------------------------------------------------------------

final targetBundle = ArgBundle(
  title: 'Target options:',
  args: [targetOption, modeOption],
);

final buildBundle = ArgBundle(
  title: 'Build options:',
  args: [jobsOption, timeoutOption, dartDefinesOption],
  subBundles: [targetBundle],
);

/// Shares [targetBundle] with [buildBundle] (a diamond when both are added to
/// the same parser).
final runBundle = ArgBundle(
  title: 'Run options:',
  args: [deviceOption],
  subBundles: [targetBundle],
);

typedef BuildConfig = ({
  String target,
  BuildMode mode,
  int? jobs,
  Duration timeout,
  List<MapEntry<String, String>> dartDefines,
});

BuildConfig parseBuildConfig(ArgResults results) => (
      target: targetOption.value(results),
      mode: modeOption.value(results),
      jobs: jobsOption.value(results),
      timeout: timeoutOption.value(results),
      dartDefines: dartDefinesOption.value(results),
    );

// --- Commands ----------------------------------------------------------------

abstract class ToolCommand extends Command<void> {
  bool get verbose => verboseFlag.value(globalResults!);

  /// Not every command registers `--jobs`, so the base class uses
  /// `valueOrDefault` rather than `value`.
  int? get jobs => jobsOption.valueOrDefault(argResults!);

  void log(String message) {
    if (verbose) stderr.writeln('[$name] $message');
  }
}

class BuildCommand extends ToolCommand {
  BuildCommand() {
    argParser.addBundle(buildBundle);
  }

  @override
  String get name => 'build';

  @override
  String get description => 'Builds the application.';

  @override
  void run() {
    final config = parseBuildConfig(argResults!);
    log('jobs: $jobs');
    print('Building ${config.target} (${config.mode.name}), '
        'jobs=${config.jobs ?? 'auto'}, timeout=${config.timeout.inSeconds}s, '
        'defines=${[
      for (final d in config.dartDefines) '${d.key}=${d.value}'
    ]}');
  }
}

class RunCommand extends ToolCommand {
  RunCommand() {
    // Both bundles include targetBundle: duplicate Arg registrations are
    // idempotent and the "Target options:" separator is emitted once.
    argParser.addBundles([buildBundle, runBundle]);
  }

  @override
  String get name => 'run';

  @override
  String get description => 'Builds and runs the application.';

  @override
  void run() {
    final config = parseBuildConfig(argResults!);
    final device = deviceOption.value(argResults!) ?? 'first available device';
    log('jobs: $jobs');
    print('Running ${config.target} (${config.mode.name}) on $device');
  }
}

class CleanCommand extends ToolCommand {
  @override
  String get name => 'clean';

  @override
  String get description => 'Deletes build output. Registers no options.';

  @override
  void run() {
    log('jobs: $jobs');
    print('Cleaned. --jobs registered: '
        '${jobsOption.isRegistered(argResults!)}');
  }
}

Future<void> main(List<String> args) async {
  final runner = CommandRunner<void>('build_tool', 'A pretend build tool.')
    ..argParser.addArg(verboseFlag)
    ..addCommand(BuildCommand())
    ..addCommand(RunCommand())
    ..addCommand(CleanCommand());

  try {
    await runner.run(args);
  } on UsageException catch (e) {
    stderr.writeln(e);
    exitCode = 64;
  }
}
