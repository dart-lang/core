// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// A `CommandRunner` CLI exercising [ArgBundle], [ValueArgBundle], diamond
/// bundle registration, `verboseOnly` options, global vs. command results,
/// and `valueOrDefault`.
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
  help: 'Verbose logging. Combine with --help to show advanced options.',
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
    .convert(
      (seconds) => Duration(seconds: seconds),
      format: (duration) => '${duration.inSeconds}',
    )
    .withDefault(const Duration(seconds: 60));

final traceSchedulerFlag = Arg.flag(
  'trace-scheduler',
  verboseOnly: true,
  help: 'Log scheduling decisions (advanced).',
);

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

class TargetBundle extends ArgBundle {
  const TargetBundle();

  @override
  String get title => 'Target options:';

  @override
  List<Arg<Object?>> get args => [targetOption, modeOption];
}

typedef BuildConfig = ({
  String target,
  BuildMode mode,
  int? jobs,
  Duration timeout,
  bool traceScheduler,
  List<MapEntry<String, String>> dartDefines,
});

/// Registers build options and parses them into a typed [BuildConfig].
class BuildConfigBundle extends ValueArgBundle<BuildConfig> {
  const BuildConfigBundle();

  @override
  String get title => 'Build options:';

  @override
  List<Arg<Object?>> get args =>
      [jobsOption, timeoutOption, traceSchedulerFlag, dartDefinesOption];

  @override
  List<ArgBundle> get subBundles => const [TargetBundle()];

  @override
  BuildConfig parse(ArgResults results) => (
        target: targetOption.value(results),
        mode: modeOption.value(results),
        jobs: jobsOption.value(results),
        timeout: timeoutOption.value(results),
        traceScheduler: traceSchedulerFlag.value(results),
        dartDefines: dartDefinesOption.value(results),
      );
}

/// Shares [TargetBundle] with [BuildConfigBundle] (a diamond when both are
/// registered on the same parser).
class RunBundle extends ArgBundle {
  const RunBundle();

  @override
  String get title => 'Run options:';

  @override
  List<Arg<Object?>> get args => [deviceOption];

  @override
  List<ArgBundle> get subBundles => const [TargetBundle()];
}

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
  BuildCommand({required bool verboseHelp}) {
    argParser.registerBundle(_config, verboseHelp: verboseHelp);
  }

  static const _config = BuildConfigBundle();

  @override
  String get name => 'build';

  @override
  String get description => 'Builds the application.';

  @override
  void run() {
    final config = _config.parse(argResults!);
    log('jobs: $jobs');
    print('Building ${config.target} (${config.mode.name}), '
        'jobs=${config.jobs ?? 'auto'}, timeout=${config.timeout.inSeconds}s, '
        'defines=${[for (final d in config.dartDefines) '${d.key}=${d.value}']}'
        '${config.traceScheduler ? ', trace-scheduler' : ''}');
  }
}

class RunCommand extends ToolCommand {
  RunCommand({required bool verboseHelp}) {
    // Both bundles include TargetBundle: duplicate Arg registrations are
    // idempotent and the "Target options:" separator is emitted once.
    argParser.registerBundles(
      const [BuildConfigBundle(), RunBundle()],
      verboseHelp: verboseHelp,
    );
  }

  @override
  String get name => 'run';

  @override
  String get description => 'Builds and runs the application.';

  @override
  void run() {
    final config = const BuildConfigBundle().parse(argResults!);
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
  final verboseHelp = args.contains('-v') || args.contains('--verbose');

  final runner = CommandRunner<void>('build_tool', 'A pretend build tool.')
    ..argParser.addArg(verboseFlag)
    ..addCommand(BuildCommand(verboseHelp: verboseHelp))
    ..addCommand(RunCommand(verboseHelp: verboseHelp))
    ..addCommand(CleanCommand());

  try {
    await runner.run(args);
  } on UsageException catch (e) {
    stderr.writeln(e);
    exitCode = 64;
  }
}
