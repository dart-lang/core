// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// A `CommandRunner` CLI that exercises [ArgBundle], [ValueArgBundle],
/// diamond bundle registration, `verboseOnly` options, global vs. command
/// results, and `valueOrDefault` reads from a shared base class.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:args/typed.dart';

enum BuildMode { debug, profile, release }

// --- Global (runner-level) options ------------------------------------------

final verboseFlag = Arg.flag(
  'verbose',
  abbr: 'v',
  negatable: false,
  help: 'Verbose logging. Combine with --help to show advanced options.',
);

// --- Shared args -------------------------------------------------------------

// String
final targetOption = Arg.string(
  'target',
  abbr: 't',
  valueHelp: 'FILE',
  help: 'The main entry-point file of the application.',
).withDefault('lib/main.dart');

// BuildMode
final modeOption = Arg.oneOf(
  'mode',
  BuildMode.values,
  abbr: 'm',
  help: 'Target build mode.',
).withDefault(BuildMode.release);

// int?
final jobsOption = Arg.integer(
  'jobs',
  abbr: 'j',
  help: 'Maximum concurrent build tasks.',
);

// Duration: an int converted with convert, then given a typed default.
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
  help: 'Log every scheduling decision (advanced).',
);

final pubFlag = Arg.flag(
  'pub',
  help: 'Run "pub get" before building.',
).withDefault(true);

final treeShakeIconsFlag = Arg.flag(
  'tree-shake-icons',
  help: 'Tree shake icon fonts. Defaults depend on --mode when omitted.',
).nullable();

// List<MapEntry<String, String>>: each element is converted (and validated
// when arguments are parsed).
final dartDefinesOption = Arg.multi(
  'dart-define',
  abbr: 'D',
  valueHelp: 'KEY=VALUE',
  splitCommas: false,
  help: 'Additional key-value pairs passed as constants to Dart.',
).convertEach(_parseDefine);

MapEntry<String, String> _parseDefine(String define) {
  final index = define.indexOf('=');
  if (index < 1) throw const FormatException('Expected KEY=VALUE.');
  return MapEntry(define.substring(0, index), define.substring(index + 1));
}

// String?
final deviceOption = Arg.string(
  'device',
  abbr: 'd',
  valueHelp: 'ID',
  help: 'The device to run on.',
);

// --- Bundles -----------------------------------------------------------------

class TargetBundle extends ArgBundle {
  const TargetBundle();

  @override
  String get title => 'Target options:';

  @override
  List<Arg<Object?>> get args => [targetOption, modeOption];
}

class PerformanceBundle extends ArgBundle {
  const PerformanceBundle();

  @override
  String get title => 'Performance options:';

  @override
  List<Arg<Object?>> get args =>
      [jobsOption, timeoutOption, traceSchedulerFlag];
}

typedef BuildConfig = ({
  String target,
  BuildMode mode,
  int? jobs,
  Duration timeout,
  bool traceScheduler,
  bool runPub,
  bool treeShakeIcons,
  List<MapEntry<String, String>> dartDefines,
});

/// Registers build options and parses them into a typed [BuildConfig].
class BuildConfigBundle extends ValueArgBundle<BuildConfig> {
  const BuildConfigBundle();

  @override
  String get title => 'Build options:';

  @override
  List<Arg<Object?>> get args =>
      [pubFlag, treeShakeIconsFlag, dartDefinesOption];

  @override
  List<ArgBundle> get subBundles => const [TargetBundle(), PerformanceBundle()];

  @override
  BuildConfig parse(ArgResults results) {
    final mode = modeOption.value(results);
    return (
      target: targetOption.value(results),
      mode: mode,
      jobs: jobsOption.value(results),
      timeout: timeoutOption.value(results),
      traceScheduler: traceSchedulerFlag.value(results),
      runPub: pubFlag.value(results),
      // Tri-state: an explicit --[no-]tree-shake-icons wins, otherwise the
      // default depends on the build mode.
      treeShakeIcons:
          treeShakeIconsFlag.value(results) ?? mode != BuildMode.debug,
      dartDefines: dartDefinesOption.value(results),
    );
  }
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
  /// Global options are read from [globalResults].
  bool get verbose => verboseFlag.value(globalResults!);

  /// Not every command registers `--jobs`, so the base class uses
  /// `valueOrDefault` rather than `value` (which would throw).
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
    log('jobs (via base class): $jobs');
    print('Building ${config.target} in ${config.mode.name} mode');
    print('  jobs:             ${config.jobs ?? 'auto'}');
    print('  timeout:          ${config.timeout.inSeconds}s');
    print('  pub get:          ${config.runPub}');
    print('  tree-shake-icons: ${config.treeShakeIcons}'
        '${treeShakeIconsFlag.wasParsed(argResults!) ? '' : ' (from mode)'}');
    print('  dart-defines:     '
        '${[for (final d in config.dartDefines) '${d.key}=${d.value}']}');
    print('  trace-scheduler:  ${config.traceScheduler}');
  }
}

class RunCommand extends ToolCommand {
  RunCommand({required bool verboseHelp}) {
    // Both bundles contain TargetBundle. Registering the same descriptor
    // instances twice is an idempotent no-op, and the "Target options:"
    // separator is only emitted once.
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
    log('jobs (via base class): $jobs');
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
    // `jobs` is not registered here: valueOrDefault returns null.
    log('jobs (via base class): $jobs');
    print('Cleaned. --jobs registered: '
        '${jobsOption.isRegistered(argResults!)}');
  }
}

/// Demonstrates the strict identity checks for unregistered or conflicting
/// descriptors.
class OopsCommand extends ToolCommand {
  OopsCommand() {
    // An unrelated, imperatively registered option that happens to share a
    // name with the `targetOption` descriptor.
    argParser.addOption('target', help: 'Not the shared --target.');
  }

  @override
  String get name => 'oops';

  @override
  String get description =>
      'Shows the errors thrown for unregistered or conflicting descriptors.';

  @override
  void run() {
    void attempt(String label, void Function() body) {
      try {
        body();
        print('$label: no error');
        // ignore: avoid_catching_errors
      } on ArgumentError catch (e) {
        print('$label:\n  ArgumentError: ${e.message}');
      }
    }

    attempt(
      'modeOption.value (never registered)',
      () => modeOption.value(argResults!),
    );
    attempt(
      'targetOption.value (same name, different registration)',
      () => targetOption.value(argResults!),
    );
    attempt(
      'argParser.addArg(targetOption) (name conflict)',
      () => argParser.addArg(targetOption),
    );
    print('targetOption.valueOrDefault: '
        '${targetOption.valueOrDefault(argResults!)}');
  }
}

Future<void> main(List<String> args) async {
  // Options are registered before parsing, so pre-scan for the verbose flag
  // to decide whether `verboseOnly` options appear in --help output.
  final verboseHelp = args.contains('-v') || args.contains('--verbose');

  final runner = CommandRunner<void>('build_tool', 'A pretend build tool.')
    ..argParser.addArg(verboseFlag)
    ..addCommand(BuildCommand(verboseHelp: verboseHelp))
    ..addCommand(RunCommand(verboseHelp: verboseHelp))
    ..addCommand(CleanCommand())
    ..addCommand(OopsCommand());

  try {
    await runner.run(args);
  } on UsageException catch (e) {
    stderr.writeln(e);
    exitCode = 64;
  }
}
