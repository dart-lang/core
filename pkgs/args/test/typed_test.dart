// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// Local variable types are written out to assert the static types of values.
// ignore_for_file: omit_local_variable_types

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:args/typed.dart';
import 'package:test/test.dart';

void main() {
  group('string', () {
    final config = Arg.string(
      'config',
      abbr: 'c',
      aliases: const ['cfg'],
      valueHelp: 'FILE',
      allowed: const ['dev.yaml', 'prod.yaml'],
      allowedHelp: const {
        'dev.yaml': 'Development config',
        'prod.yaml': 'Production config',
      },
      help: 'Config',
    );
    final target =
        Arg.string('target', help: 'Target').withDefault('lib/main.dart');
    final user = Arg.string('user', help: 'User').required();

    test('is nullable without a default and respects abbr and aliases', () {
      final parser = ArgParser()..addArg(config);
      final emptyResults = parser.parse([]);
      final String? omitted = config.value(emptyResults);
      expect(omitted, isNull);
      expect(emptyResults.options.contains('config'), isFalse);
      expect(config.isRegistered(emptyResults), isTrue);
      expect(config.wasParsed(emptyResults), isFalse);
      expect(parser.options['config']!.arg, same(config));
      expect(parser.usage, contains('--config=<FILE>'));
      expect(parser.usage, contains('Development config'));

      final abbrResults = parser.parse(['-c', 'dev.yaml']);
      expect(config.value(abbrResults), 'dev.yaml');
      expect(config.wasParsed(abbrResults), isTrue);

      final aliasResults = parser.parse(['--cfg', 'prod.yaml']);
      expect(config.value(aliasResults), 'prod.yaml');
      expect(config.wasParsed(aliasResults), isTrue);
    });

    test('withDefault is non-nullable and shows the default in usage', () {
      final parser = ArgParser()..addArg(target);
      final emptyResults = parser.parse([]);
      final String omitted = target.value(emptyResults);
      expect(omitted, 'lib/main.dart');
      expect(target.wasParsed(emptyResults), isFalse);
      expect(target.valueIfParsed(emptyResults), isNull);

      final parsedResults = parser.parse(['--target=a.dart']);
      expect(target.value(parsedResults), 'a.dart');
      expect(target.wasParsed(parsedResults), isTrue);
      expect(target.valueIfParsed(parsedResults), 'a.dart');
      expect(parser.usage, contains('(defaults to "lib/main.dart")'));
    });

    test('required is non-nullable and fails parsing when omitted', () {
      final help = Arg.flag('help', abbr: 'h', help: 'Help');
      final parser = ArgParser()..addArgs([help, user]);
      final String value = user.value(parser.parse(['--user=jake']));
      expect(value, 'jake');
      expect(user.defaultsTo, isNull);
      expect(user.mandatory, isTrue);
      expect(() => parser.parse([]), throwsA(isA<ArgParserException>()));
      expect(parser.usage, contains('(mandatory)'));

      // --help bypasses mandatory checks in ArgParser; reading value throws
      // StateError instead of a cast error.
      final helpResults = parser.parse(['--help']);
      expect(() => user.value(helpResults), throwsStateError);
      expect(
          () => user.valueOrDefault(ArgParser().parse([])), throwsStateError);
    });
  });

  group('integer', () {
    final jobs = Arg.integer('jobs', help: 'Jobs');
    final timeout = Arg.integer('timeout', help: 'Timeout').withDefault(60);

    test('parses values and defaults', () {
      final parser = ArgParser()..addArgs([jobs, timeout]);
      final results = parser.parse(['--jobs=8']);
      final int? jobsValue = jobs.value(results);
      final int timeoutValue = timeout.value(results);
      expect(jobsValue, 8);
      expect(timeoutValue, 60);
      expect(jobs.value(parser.parse([])), isNull);
      expect(parser.usage, contains('(defaults to "60")'));
    });

    test('supports typed List<int> allowed and Map<int, String> allowedHelp',
        () {
      final level = Arg.integer(
        'level',
        abbr: 'O',
        allowed: const [0, 1, 2],
        allowedHelp: const {0: 'None', 1: 'Basic', 2: 'Aggressive'},
        help: 'Optimization level',
      ).withDefault(1);
      final parser = ArgParser()..addArg(level);

      expect(parser.options['level']!.allowed, ['0', '1', '2']);
      expect(
        parser.options['level']!.allowedHelp,
        {'0': 'None', '1': 'Basic', '2': 'Aggressive'},
      );
      expect(level.value(parser.parse([])), 1);
      expect(level.value(parser.parse(['-O', '2'])), 2);
      expect(
        () => parser.parse(['--level=3']),
        throwsA(isA<ArgParserException>()),
      );
      expect(
        () => parser.parse(['--level=fast']),
        throwsA(isA<ArgParserException>()),
      );
    });

    test(
      'rejects non-integers at parse time and throws FormatException with '
      'option name on unvalidated ArgResults',
      () {
        final parser = ArgParser()..addArg(jobs);
        expect(
          () => parser.parse(['--jobs=abc']),
          throwsA(
            isA<ArgParserException>().having(
              (e) => e.message,
              'message',
              'Invalid integer value "abc" for option "--jobs".',
            ),
          ),
        );

        final fakeBadInt = _FakeArgResults({'jobs': 'not-a-number'});
        expect(
          () => jobs.value(fakeBadInt),
          throwsA(
            isA<FormatException>()
                .having((e) => e.source, 'source', 'not-a-number')
                .having(
                  (e) => e.message,
                  'message',
                  contains('Invalid integer value for option "--jobs"'),
                ),
          ),
        );
      },
    );
  });

  group('oneOf', () {
    test('uses enum names', () {
      final mode = Arg.oneOf('mode', TestMode.values, help: 'Mode')
          .withDefault(TestMode.release);
      final parser = ArgParser()..addArg(mode);
      final TestMode omitted = mode.value(parser.parse([]));
      expect(omitted, TestMode.release);
      expect(mode.value(parser.parse(['--mode=debug'])), TestMode.debug);
      expect(parser.options['mode']!.allowed, ['debug', 'release']);
      expect(parser.options['mode']!.defaultsTo, 'release');
      expect(
        () => parser.parse(['--mode=profile']),
        throwsA(isA<ArgParserException>()),
      );
    });

    test('uses CliEnum names and help and rejects Dart identifier names', () {
      final strategy = Arg.oneOf(
        'strategy',
        TestStrategy.values,
        help: 'Strategy',
      );
      final parser = ArgParser()..addArg(strategy);
      final TestStrategy? omitted = strategy.value(parser.parse([]));
      expect(omitted, isNull);
      expect(
        strategy.value(parser.parse(['--strategy=safe-path'])),
        TestStrategy.safePath,
      );
      expect(
        parser.options['strategy']!.allowedHelp,
        {'fast-path': 'Go fast.', 'safe-path': 'Go safely.'},
      );
      expect(
        () => parser.parse(['--strategy=safePath']),
        throwsA(isA<ArgParserException>()),
      );
    });

    test('preserves CliEnum help when values are upcast or mixed List<Enum>',
        () {
      final upcastValues = <Enum>[...TestStrategy.values];
      final upcastOne = Arg.oneOf('one', upcastValues, help: 'One');
      final upcastMany = Arg.manyOf('many', upcastValues, help: 'Many');
      final mixedValues = <Enum>[TestStrategy.fastPath, TestMode.debug];
      final mixed = Arg.oneOf('mixed', mixedValues, help: 'Mixed');
      final parser = ArgParser()..addArgs([upcastOne, upcastMany, mixed]);

      expect(
        parser.options['one']!.allowedHelp,
        {'fast-path': 'Go fast.', 'safe-path': 'Go safely.'},
      );
      expect(
        parser.options['many']!.allowedHelp,
        {'fast-path': 'Go fast.', 'safe-path': 'Go safely.'},
      );
      expect(
        parser.options['mixed']!.allowedHelp,
        {'fast-path': 'Go fast.'},
      );
    });

    test(
      'uses nameMapper and throws FormatException with option name on '
      'unvalidated ArgResults',
      () {
        final mode = Arg.oneOf(
          'mode',
          TestMode.values,
          nameMapper: (mode) => mode.name.toUpperCase(),
          help: 'Mode',
        ).withDefault(TestMode.debug);
        final parser = ArgParser()..addArg(mode);
        expect(mode.value(parser.parse(['--mode=RELEASE'])), TestMode.release);
        expect(parser.options['mode']!.defaultsTo, 'DEBUG');
        expect(
          () => parser.parse(['--mode=debug']),
          throwsA(isA<ArgParserException>()),
        );

        final fakeBadEnum = _FakeArgResults({'mode': 'debug'});
        expect(
          () => mode.value(fakeBadEnum),
          throwsA(
            isA<FormatException>()
                .having((e) => e.source, 'source', 'debug')
                .having(
                  (e) => e.message,
                  'message',
                  contains('Invalid enum value for option "--mode"'),
                ),
          ),
        );
      },
    );
  });

  group('manyOf', () {
    test('parses multiple enum values, defaults, and rejects invalid values',
        () {
      final modes = Arg.manyOf(
        'modes',
        TestMode.values,
        help: 'Build modes',
      );
      final withDefaults = Arg.manyOf(
        'targets',
        TestMode.values,
        help: 'Default modes',
      ).withDefault(const [TestMode.debug, TestMode.release]);
      final parser = ArgParser()..addArgs([modes, withDefaults]);

      final List<TestMode> omitted = modes.value(parser.parse([]));
      expect(omitted, isEmpty);
      expect(() => omitted.add(TestMode.debug), throwsUnsupportedError);

      final List<TestMode> defaulted = withDefaults.value(parser.parse([]));
      expect(defaulted, [TestMode.debug, TestMode.release]);
      expect(() => defaulted.add(TestMode.debug), throwsUnsupportedError);
      expect(parser.options['targets']!.defaultsTo, ['debug', 'release']);

      final parsed = parser.parse(['--modes=release,debug', '--modes=release']);
      expect(
        modes.value(parsed),
        [TestMode.release, TestMode.debug, TestMode.release],
      );
      expect(
        () => parser.parse(['--modes=profile']),
        throwsA(isA<ArgParserException>()),
      );
    });

    test('supports CliEnum, nameMapper, and convertEach', () {
      final strategies = Arg.manyOf(
        'strategies',
        TestStrategy.values,
        help: 'Strategies',
      );
      final labels = Arg.manyOf(
        'modes',
        TestMode.values,
        nameMapper: (m) => m.name.toUpperCase(),
        help: 'Modes',
      ).convertEach((m) => 'mode:${m.name}');

      final parser = ArgParser()..addArgs([strategies, labels]);
      expect(
        parser.options['strategies']!.allowedHelp,
        {'fast-path': 'Go fast.', 'safe-path': 'Go safely.'},
      );
      final results = parser.parse([
        '--strategies=fast-path,safe-path',
        '--modes=DEBUG,RELEASE',
      ]);
      expect(
        strategies.value(results),
        [TestStrategy.fastPath, TestStrategy.safePath],
      );
      expect(labels.value(results), ['mode:debug', 'mode:release']);
      expect(
        () => parser.parse(['--strategies=fastPath']),
        throwsA(isA<ArgParserException>()),
      );
    });
  });

  group('flag', () {
    final verbose = Arg.flag('verbose', abbr: 'v', help: 'Verbose');
    final pub = Arg.flag('pub', help: 'Pub').withDefault(true);
    final treeShake = Arg.flag('tree-shake', help: 'Tree shake').nullable();

    test('defaults to false, or the value passed to withDefault', () {
      final parser = ArgParser()..addArgs([verbose, pub]);
      final results = parser.parse([]);
      final bool verboseValue = verbose.value(results);
      expect(verboseValue, isFalse);
      expect(pub.value(results), isTrue);
      expect(verbose.value(parser.parse(['-v'])), isTrue);
      expect(pub.value(parser.parse(['--no-pub'])), isFalse);
      expect(parser.usage, contains('(defaults to on)'));
    });

    test('valueIfParsed is tri-state', () {
      final parser = ArgParser()..addArg(verbose);
      expect(verbose.valueIfParsed(parser.parse([])), isNull);
      expect(verbose.valueIfParsed(parser.parse(['--verbose'])), isTrue);
      expect(verbose.valueIfParsed(parser.parse(['--no-verbose'])), isFalse);
    });

    test('nullable creates a tri-state bool? flag with null parser default',
        () {
      final parser = ArgParser()..addArg(treeShake);
      expect(parser.options['tree-shake']!.defaultsTo, isNull);
      expect(treeShake.defaultsTo, isNull);

      final omittedResults = parser.parse([]);
      final bool? omitted = treeShake.value(omittedResults);
      expect(omitted, isNull);
      expect(omittedResults['tree-shake'], isNull);
      expect(omittedResults.options.contains('tree-shake'), isFalse);
      expect(treeShake.wasParsed(omittedResults), isFalse);
      expect(treeShake.isRegistered(omittedResults), isTrue);
      expect(treeShake.valueOrDefault(ArgParser().parse([])), isNull);

      final enabledResults = parser.parse(['--tree-shake']);
      expect(treeShake.value(enabledResults), isTrue);
      expect(treeShake.wasParsed(enabledResults), isTrue);

      final disabledResults = parser.parse(['--no-tree-shake']);
      expect(treeShake.value(disabledResults), isFalse);
      expect(treeShake.wasParsed(disabledResults), isTrue);
    });

    test('supports hideNegatedUsage and negatable: false', () {
      final quietNegation = Arg.flag(
        'color',
        help: 'Use ANSI colors.',
        hideNegatedUsage: true,
      );
      final nonNegatable = Arg.flag(
        'only-enable',
        help: 'Cannot be negated.',
        negatable: false,
      ).nullable();

      final parser = ArgParser()..addArgs([quietNegation, nonNegatable]);

      expect(parser.usage, contains('--color'));
      expect(parser.usage, isNot(contains('--[no-]color')));
      expect(quietNegation.value(parser.parse(['--no-color'])), isFalse);

      expect(parser.options['only-enable']!.negatable, isFalse);
      expect(
        () => parser.parse(['--no-only-enable']),
        throwsA(isA<ArgParserException>()),
      );
    });
  });

  group('multi', () {
    test('defaults to an empty unmodifiable list and respects splitCommas', () {
      final tags = Arg.multi('tag', help: 'Tags');
      final headers = Arg.multi(
        'header',
        help: 'HTTP headers',
        splitCommas: false,
      );
      final parser = ArgParser()..addArgs([tags, headers]);

      final List<String> omitted = tags.value(parser.parse([]));
      expect(omitted, isEmpty);
      expect(() => omitted.add('x'), throwsUnsupportedError);

      final parsed = parser.parse([
        '--tag=a,b',
        '--tag=c',
        '--header=Accept: a,b',
      ]);
      final tagValues = tags.value(parsed);
      expect(tagValues, ['a', 'b', 'c']);
      expect(() => tagValues.add('d'), throwsUnsupportedError);

      final headerValues = headers.value(parsed);
      expect(headerValues, ['Accept: a,b']);
      expect(headerValues.clear, throwsUnsupportedError);
    });

    test('withDefault returns an unmodifiable copy isolated from caller list',
        () {
      final mutableDefaults = ['x', 'y'];
      final tags = Arg.multi('tag', help: 'Tags').withDefault(mutableDefaults);
      mutableDefaults.add('mutated');

      final parser = ArgParser()..addArg(tags);
      final omitted = tags.value(parser.parse([]));
      expect(omitted, ['x', 'y']);
      expect(parser.options['tag']!.defaultsTo, ['x', 'y']);
      expect(() => omitted.add('z'), throwsUnsupportedError);

      final fallback = tags.valueOrDefault(ArgParser().parse([]));
      expect(fallback, ['x', 'y']);
      expect(() => fallback.add('z'), throwsUnsupportedError);
    });

    test('convertEach converts, validates, formats defaults, and chains', () {
      final ports = Arg.multi('port', help: 'Ports').convertEach(int.parse);
      final durations = Arg.multi('delay', help: 'Delays')
          .convertEach(int.parse)
          .convertEach(
            (seconds) => Duration(seconds: seconds),
            format: (duration) => '${duration.inSeconds}s',
          )
          .withDefault(
              [const Duration(seconds: 5), const Duration(seconds: 10)]);

      final parser = ArgParser()..addArgs([ports, durations]);
      final List<int> portValues = ports.value(parser.parse(['--port=1,2']));
      expect(portValues, [1, 2]);
      expect(ports.value(parser.parse([])), isEmpty);

      final List<Duration> defaultDelays = durations.value(parser.parse([]));
      expect(
        defaultDelays,
        [const Duration(seconds: 5), const Duration(seconds: 10)],
      );
      expect(
        () => defaultDelays.add(Duration.zero),
        throwsUnsupportedError,
      );
      expect(parser.usage, contains('(defaults to "5s", "10s")'));
      expect(
        durations.value(parser.parse(['--delay=3,7'])),
        [const Duration(seconds: 3), const Duration(seconds: 7)],
      );

      expect(
        () => parser.parse(['--port=1,two']),
        throwsA(
          isA<ArgParserException>().having(
            (e) => e.message,
            'message',
            startsWith('Invalid value "two" for option "--port": '),
          ),
        ),
      );

      final fakeBadMulti = _FakeArgResults({
        'port': ['1', 'two'],
      });
      expect(
        () => ports.value(fakeBadMulti),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('Invalid value for option "--port"'),
          ),
        ),
      );
    });
  });

  group('convert', () {
    final packages =
        Arg.string('packages', help: 'Packages').convert(Uri.parse);
    final timeout = Arg.integer('timeout', help: 'Timeout').convert(
      (seconds) {
        if (seconds <= 0) {
          throw const FormatException('Must be positive.');
        }
        return Duration(seconds: seconds);
      },
      format: (duration) => '${duration.inSeconds}',
    ).withDefault(const Duration(seconds: 60));
    final bareError = Arg.string('bare', help: 'Bare')
        .convert((_) => throw const FormatException());

    test('converts to the type returned by the conversion', () {
      final parser = ArgParser()..addArgs([packages, timeout]);
      final results = parser.parse(['--packages=file:///a', '--timeout=5']);
      final Uri? packagesValue = packages.value(results);
      final Duration timeoutValue = timeout.value(results);
      expect(packagesValue, Uri.parse('file:///a'));
      expect(timeoutValue, const Duration(seconds: 5));
    });

    test('uses the typed default and formats it for usage', () {
      final parser = ArgParser()..addArgs([packages, timeout]);
      final results = parser.parse([]);
      expect(packages.value(results), isNull);
      expect(timeout.value(results), const Duration(seconds: 60));
      expect(parser.usage, contains('(defaults to "60")'));
    });

    test('reports FormatExceptions with clean messages when parsing', () {
      final parser = ArgParser()..addArgs([packages, timeout, bareError]);
      expect(
        () => parser.parse(['--timeout=soon']),
        throwsA(
          isA<ArgParserException>().having(
            (e) => e.message,
            'message',
            'Invalid integer value "soon" for option "--timeout".',
          ),
        ),
      );
      expect(
        () => parser.parse(['--timeout=-5']),
        throwsA(
          isA<ArgParserException>().having(
            (e) => e.message,
            'message',
            'Invalid value "-5" for option "--timeout": Must be positive.',
          ),
        ),
      );
      expect(
        () => parser.parse(['--bare=oops']),
        throwsA(
          isA<ArgParserException>().having(
            (e) => e.message,
            'message',
            'Invalid value "oops" for option "--bare".',
          ),
        ),
      );
      expect(
        () => parser.parse(['--packages=::']),
        throwsA(
          isA<ArgParserException>().having(
            (e) => e.message,
            'message',
            startsWith('Invalid value "::" for option "--packages": '),
          ),
        ),
      );

      final fakeBadUri = _FakeArgResults({'packages': '::'});
      expect(
        () => packages.value(fakeBadUri),
        throwsA(
          isA<FormatException>().having((e) => e.source, 'source', '::').having(
                (e) => e.message,
                'message',
                contains('Invalid value for option "--packages"'),
              ),
        ),
      );

      final echoesFlag = Arg.string('tag', help: 'Tag').convert(
        (raw) => throw FormatException('Bad token "--tag" in "$raw".', raw),
      );
      final fakeEcho = _FakeArgResults({'tag': '--tag'});
      expect(
        () => echoesFlag.value(fakeEcho),
        throwsA(
          isA<FormatException>()
              .having((e) => e.source, 'source', '--tag')
              .having(
                (e) => e.message,
                'message',
                'Invalid value for option "--tag": '
                    'Bad token "--tag" in "--tag".',
              ),
        ),
      );
    });

    test('can be chained and made required', () {
      final port = Arg.string('port', help: 'Port')
          .convert(int.parse)
          .convert((port) => Uri(scheme: 'http', host: 'localhost', port: port))
          .required();
      final parser = ArgParser()..addArg(port);
      final Uri value = port.value(parser.parse(['--port=8080']));
      expect(value, Uri.parse('http://localhost:8080'));
      expect(() => parser.parse([]), throwsA(isA<ArgParserException>()));
    });
  });

  group('registration, identity, and non-const diagnostics', () {
    Arg<String> makeTarget() =>
        Arg.string('target', help: 'Target').withDefault('a');
    final target = makeTarget();

    final commonFatalWarnings = Arg.flag(
      'fatal-warnings',
      help: 'Common logger fatal warnings',
    );
    final analyzeFatalWarnings = Arg.flag(
      'fatal-warnings',
      help: 'Analyze exit code fatal warnings',
    ).withDefault(true);
    final stringCollision = Arg.string(
      'fatal-warnings',
      help: 'Colliding string option',
    );

    test('registering the same instance twice is idempotent', () {
      final parser = ArgParser()
        ..addArg(target)
        ..addArg(target);
      expect(parser.options.keys, ['target']);
      expect(parser.options['target']!.arg, same(target));
    });

    test('conflicting registrations throw with hint on identical metadata', () {
      final parser = ArgParser()..addArg(target);
      expect(
        () => parser.addArg(makeTarget()),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Conflicting Arg'),
              contains('Hint:'),
              contains('static final'),
            ),
          ),
        ),
      );

      // Multi-option with identical list defaults also triggers the hint.
      Arg<List<String>> makeTags() =>
          Arg.multi('tag', help: 'Tags').withDefault(['a', 'b']);
      final multiParser = ArgParser()..addArg(makeTags());
      expect(
        () => multiParser.addArg(makeTags()),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('Hint:'),
          ),
        ),
      );

      // Conflict with imperative option omits the identity hint.
      expect(
        () => (ArgParser()..addOption('target')).addArg(target),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('imperative option'),
              isNot(contains('Hint:')),
            ),
          ),
        ),
      );
    });

    test(
      'same-metadata different-instance lookup throws helpful hint in value, '
      'wasParsed, and valueOrDefault',
      () {
        final results =
            (ArgParser()..addArg(makeTarget())).parse(['--target=z']);
        expect(target.isRegistered(results), isFalse);
        expect(
          () => target.value(results),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('identical metadata'),
                contains('Hint:'),
                contains('static final'),
              ),
            ),
          ),
        );
        expect(
          () => target.wasParsed(results),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('Hint:'),
            ),
          ),
        );
        expect(
          () => target.valueOrDefault(results),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('identical metadata'),
                contains('valueOrDefault()'),
                contains('Hint:'),
              ),
            ),
          ),
        );

        final empty = ArgParser().parse([]);
        expect(() => target.value(empty), throwsArgumentError);
        expect(target.valueOrDefault(empty), 'a');
      },
    );

    test(
      'imperative option or distinct Arg with same name falls back on '
      'valueOrDefault without throwing',
      () {
        final imperativeParser = ArgParser()
          ..addFlag(
            'fatal-warnings',
            defaultsTo: true,
            help: 'Imperative flag',
          );
        final imperativeResults = imperativeParser.parse(['--fatal-warnings']);
        expect(commonFatalWarnings.isRegistered(imperativeResults), isFalse);
        expect(
          () => commonFatalWarnings.value(imperativeResults),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('was not registered using this Arg'),
            ),
          ),
        );
        expect(commonFatalWarnings.valueOrDefault(imperativeResults), isFalse);

        final analyzeParser = ArgParser()..addArg(analyzeFatalWarnings);
        final analyzeResults = analyzeParser.parse([]);
        expect(analyzeFatalWarnings.value(analyzeResults), isTrue);
        expect(
          () => commonFatalWarnings.value(analyzeResults),
          throwsArgumentError,
        );
        expect(
          () => stringCollision.value(analyzeResults),
          throwsArgumentError,
        );
        expect(commonFatalWarnings.valueOrDefault(analyzeResults), isFalse);
        expect(stringCollision.valueOrDefault(analyzeResults), isNull);
      },
    );

    test('supports verboseOnly, hide, and help overrides', () {
      final advanced = Arg.flag(
        'advanced',
        help: 'Advanced',
        verboseOnly: true,
      );
      expect((ArgParser()..addArg(advanced)).usage, isEmpty);
      expect(
        (ArgParser()..addArg(advanced, verboseHelp: true)).usage,
        contains('--[no-]advanced'),
      );
      final overridden = ArgParser()..addArg(target, help: 'Overridden');
      expect(overridden.usage, contains('Overridden'));
      expect(overridden.options['target']!.arg, same(target));
      expect((ArgParser()..addArg(target, hide: true)).usage, isEmpty);
    });
  });

  group('bundles, CommandRunner, copyTo, and test doubles', () {
    test('registers bundles and reports conversion errors as usage errors',
        () async {
      final runner = CommandRunner<_Config>('tool', 'A tool.')
        ..argParser.addArg(_verbose)
        ..addCommand(_BuildCommand());

      final config = await runner.run(['-v', 'build', '--port=80', '-Da=1']);
      expect(config!.verbose, isTrue);
      expect(config.port, 80);
      expect(config.defines, {'a': '1'});

      expect(
        () => runner.run(['build', '--port=http']),
        throwsA(
          isA<UsageException>()
              .having((e) => e.message, 'message', contains('"http"')),
        ),
      );
      expect(
        () => runner.run(['build', '--port=80', '-Dnope']),
        throwsA(isA<UsageException>()),
      );
    });

    test('ArgBundle hide and verboseHelp overrides propagate to sub-bundles',
        () {
      const bundle = _VisibilityBundle();

      final defaultParser = ArgParser()..registerBundle(bundle);
      expect(defaultParser.options['visible-opt']!.hide, isFalse);
      expect(defaultParser.options['hidden-opt']!.hide, isTrue);
      expect(defaultParser.options['verbose-opt']!.hide, isTrue);
      expect(defaultParser.options['sub-hidden-opt']!.hide, isTrue);

      final unhiddenParser = ArgParser()..registerBundle(bundle, hide: false);
      expect(unhiddenParser.options['visible-opt']!.hide, isFalse);
      expect(unhiddenParser.options['hidden-opt']!.hide, isFalse);
      expect(unhiddenParser.options['verbose-opt']!.hide, isFalse);
      expect(unhiddenParser.options['sub-hidden-opt']!.hide, isFalse);

      final forcedHiddenParser = ArgParser()
        ..registerBundles(const [bundle], verboseHelp: true, hide: true);
      expect(forcedHiddenParser.options['visible-opt']!.hide, isTrue);
      expect(forcedHiddenParser.options['hidden-opt']!.hide, isTrue);
      expect(forcedHiddenParser.options['verbose-opt']!.hide, isTrue);
      expect(forcedHiddenParser.options['sub-hidden-opt']!.hide, isTrue);
    });

    test('aliases, allowed, and allowedHelp are unmodifiable copies', () {
      final aliases = ['c'];
      final allowed = ['debug', 'release'];
      final allowedHelp = {'debug': 'Debug mode', 'release': 'Release mode'};

      final opt = Arg.string(
        'config',
        help: 'Config',
        aliases: aliases,
        allowed: allowed,
        allowedHelp: allowedHelp,
      );

      aliases.add('cfg');
      allowed.add('profile');
      allowedHelp['profile'] = 'Profile mode';

      expect(opt.aliases, ['c']);
      expect(opt.allowed, ['debug', 'release']);
      expect(
          opt.allowedHelp, {'debug': 'Debug mode', 'release': 'Release mode'});
      expect(() => opt.aliases.add('x'), throwsUnsupportedError);
      expect(() => opt.allowed!.add('x'), throwsUnsupportedError);
      expect(() => opt.allowedHelp!['x'] = 'x', throwsUnsupportedError);
    });

    test('titles are added once across diamond sub-bundles', () {
      final parser = ArgParser()
        ..registerBundles(const [_BuildBundle(), _ServeBundle()]);
      expect('Network options:'.allMatches(parser.usage), hasLength(1));
    });

    test(
      'titled parent skips orphaned header when only a titled sub-bundle '
      'contributes options',
      () {
        final parser = ArgParser()
          ..registerBundle(const _TitledGroupingBundle())
          ..registerBundle(const _TitledGroupingBundle());
        expect(parser.usage, isNot(contains('Grouping options:')));
        expect('Network options:'.allMatches(parser.usage), hasLength(1));
      },
    );

    test(
      'titled parent emits header once when an untitled sub-bundle contributes '
      'visible options',
      () {
        final parser = ArgParser()
          ..registerBundle(const _TitledUntitledChildBundle())
          ..registerBundle(const _TitledUntitledChildBundle());
        expect('Grouping options:'.allMatches(parser.usage), hasLength(1));
      },
    );

    test(
      'titled bundle omits header when all options are hidden or verbose-only',
      () {
        final hiddenOnly = ArgParser()
          ..registerBundle(const _HiddenOnlyBundle());
        expect(hiddenOnly.usage, isNot(contains('Hidden options:')));

        final verboseHidden = ArgParser()
          ..registerBundle(const _VerboseOnlyBundle());
        expect(verboseHidden.usage, isNot(contains('Verbose options:')));

        final verboseShown = ArgParser()
          ..registerBundle(const _VerboseOnlyBundle(), verboseHelp: true);
        expect('Verbose options:'.allMatches(verboseShown.usage), hasLength(1));

        final forcedHidden = ArgParser()
          ..registerBundle(const _NetworkBundle(), hide: true);
        expect(forcedHidden.usage, isNot(contains('Network options:')));
      },
    );

    test('ValueArgBundle registers options and parses into a typed value', () {
      const bundle = _ServerValueBundle();
      final parser = ArgParser()..registerBundle(bundle);

      final defaultConfig = bundle.parse(parser.parse(['--port=8080']));
      expect(defaultConfig.port, 8080);
      expect(defaultConfig.defines, isEmpty);

      final customConfig = bundle.parse(
        parser.parse(['--port=9090', '-Denv=prod', '-Ddebug=false']),
      );
      expect(customConfig.port, 9090);
      expect(customConfig.defines, {'env': 'prod', 'debug': 'false'});
    });

    test('ArgBundle.register evaluates args and subBundles once recursively',
        () {
      final leaf = _CountingLeafBundle();
      final parent = _CountingParentBundle(leaf);
      final parser = ArgParser()..registerBundle(parent);

      expect(parent.argsCalls, 1);
      expect(parent.subBundlesCalls, 1);
      expect(leaf.argsCalls, 1);
      expect(leaf.subBundlesCalls, 1);
      expect('Counting parent:'.allMatches(parser.usage), hasLength(1));
    });

    test(
      'Option.copyTo, imperative ArgParser clones, and FakeArgResults preserve '
      'typed lookup',
      () {
        final portOpt =
            Arg.integer('port', help: 'Port number').withDefault(8080);
        final targetOpt = Arg.string('target', help: 'Target file')
            .withDefault('lib/main.dart');
        final tagsOpt =
            Arg.multi('tag', help: 'Build tags').withDefault(const ['ci']);
        final triOpt = Arg.flag('tri', help: 'Tri-state flag').nullable();
        final uriOpt = Arg.string('uri', help: 'URI').convert(Uri.parse);

        final sourceParser = ArgParser()
          ..addArgs([portOpt, targetOpt, tagsOpt, triOpt, uriOpt]);

        // 1. Lossless copy via Option.copyTo preserves Arg & validators.
        final copiedParser = ArgParser();
        for (final option in sourceParser.options.values) {
          option.copyTo(copiedParser, hide: true);
        }
        expect(copiedParser.options['port']!.hide, isTrue);
        expect(copiedParser.options['port']!.arg, same(portOpt));
        expect(portOpt.isRegisteredOnParser(copiedParser), isTrue);
        expect(tagsOpt.isRegisteredOnParser(copiedParser), isTrue);
        expect(triOpt.isRegisteredOnParser(copiedParser), isTrue);
        expect(
          () => copiedParser.parse(['--port=invalid']),
          throwsA(isA<ArgParserException>()),
        );
        expect(
          () => copiedParser.parse(['--uri=::']),
          throwsA(isA<ArgParserException>()),
        );
        final copiedResults = copiedParser.parse(['--port=9090', '--tri']);
        expect(portOpt.value(copiedResults), 9090);
        expect(portOpt.wasParsed(copiedResults), isTrue);
        expect(tagsOpt.value(copiedResults), ['ci']);
        expect(triOpt.value(copiedResults), isTrue);

        // 2. Wholesale imperative clone fallback.
        final imperativeClone = ArgParser();
        for (final option in sourceParser.options.values) {
          if (option.isFlag) {
            imperativeClone.addFlag(
              option.name,
              help: option.help,
              defaultsTo: option.defaultsTo as bool?,
            );
          } else if (option.isMultiple) {
            imperativeClone.addMultiOption(
              option.name,
              help: option.help,
              defaultsTo: option.defaultsTo as List<String>?,
            );
          } else {
            imperativeClone.addOption(
              option.name,
              help: option.help,
              defaultsTo: option.defaultsTo as String?,
            );
          }
        }
        expect(portOpt.isRegisteredOnParser(imperativeClone), isTrue);
        expect(targetOpt.isRegisteredOnParser(imperativeClone), isTrue);
        expect(tagsOpt.isRegisteredOnParser(imperativeClone), isTrue);
        expect(triOpt.isRegisteredOnParser(imperativeClone), isTrue);
        final cloneResults = imperativeClone.parse(['--target=lib/other.dart']);
        expect(targetOpt.value(cloneResults), 'lib/other.dart');
        expect(targetOpt.wasParsed(cloneResults), isTrue);
        expect(triOpt.value(cloneResults), isNull);

        // 3. Custom FakeArgResults implementing ArgResults works cleanly.
        final fakeResults = _FakeArgResults({'target': 'lib/fake.dart'});
        expect(targetOpt.isRegistered(fakeResults), isTrue);
        expect(targetOpt.wasParsed(fakeResults), isTrue);
        expect(targetOpt.value(fakeResults), 'lib/fake.dart');
        expect(portOpt.value(fakeResults), 8080);
        expect(triOpt.value(fakeResults), isNull);
      },
    );
  });
}

enum TestMode { debug, release }

enum TestStrategy implements CliEnum {
  fastPath('fast-path', 'Go fast.'),
  safePath('safe-path', 'Go safely.');

  const TestStrategy(this.cliName, this.helpText);

  @override
  final String cliName;

  @override
  final String helpText;
}

typedef _Config = ({bool verbose, int port, Map<String, String> defines});

final _verbose = Arg.flag('verbose', abbr: 'v', help: 'Verbose');
final _port = Arg.integer('port', help: 'Port').required();
final _defines = Arg.multi('define', abbr: 'D', help: 'Defines').convertEach(
  (define) => switch (define.split('=')) {
    [final key, final value] => MapEntry(key, value),
    _ => throw const FormatException('Expected KEY=VALUE.'),
  },
);

class _NetworkBundle extends ArgBundle {
  const _NetworkBundle();

  @override
  String get title => 'Network options:';

  @override
  List<Arg<Object?>> get args => [_port];
}

class _BuildBundle extends ArgBundle {
  const _BuildBundle();

  @override
  List<Arg<Object?>> get args => [_defines];

  @override
  List<ArgBundle> get subBundles => const [_NetworkBundle()];
}

class _ServeBundle extends ArgBundle {
  const _ServeBundle();

  @override
  List<ArgBundle> get subBundles => const [_NetworkBundle()];
}

class _TitledGroupingBundle extends ArgBundle {
  const _TitledGroupingBundle();

  @override
  String get title => 'Grouping options:';

  @override
  List<ArgBundle> get subBundles => const [_NetworkBundle()];
}

class _ServerValueBundle
    extends ValueArgBundle<({int port, Map<String, String> defines})> {
  const _ServerValueBundle();

  @override
  List<Arg<Object?>> get args => [_defines];

  @override
  List<ArgBundle> get subBundles => const [_NetworkBundle()];

  @override
  ({int port, Map<String, String> defines}) parse(ArgResults results) => (
        port: _port.value(results),
        defines: Map.fromEntries(_defines.value(results)),
      );
}

class _BuildCommand extends Command<_Config> {
  _BuildCommand() {
    argParser.registerBundle(const _BuildBundle());
  }

  @override
  String get name => 'build';

  @override
  String get description => 'Builds.';

  @override
  _Config run() => (
        verbose: _verbose.value(globalResults!),
        port: _port.value(argResults!),
        defines: Map.fromEntries(_defines.value(argResults!)),
      );
}

class _VisibilityBundle extends ArgBundle {
  const _VisibilityBundle();

  static final visibleOpt = Arg.flag(
    'visible-opt',
    help: 'Visible option',
  );
  static final hiddenOpt = Arg.flag(
    'hidden-opt',
    help: 'Hidden option',
    hide: true,
  );
  static final verboseOpt = Arg.flag(
    'verbose-opt',
    help: 'Verbose-only option',
    verboseOnly: true,
  );

  @override
  List<Arg<Object?>> get args => [
        visibleOpt,
        hiddenOpt,
        verboseOpt,
      ];

  @override
  List<ArgBundle> get subBundles => const [_SubVisibilityBundle()];
}

class _SubVisibilityBundle extends ArgBundle {
  const _SubVisibilityBundle();

  static final subHiddenOpt = Arg.flag(
    'sub-hidden-opt',
    help: 'Sub-bundle hidden option',
    hide: true,
  );

  @override
  List<Arg<Object?>> get args => [subHiddenOpt];
}

class _TitledUntitledChildBundle extends ArgBundle {
  const _TitledUntitledChildBundle();

  @override
  String get title => 'Grouping options:';

  @override
  List<ArgBundle> get subBundles => const [_UntitledPortBundle()];
}

class _UntitledPortBundle extends ArgBundle {
  const _UntitledPortBundle();

  @override
  List<Arg<Object?>> get args => [_port];
}

class _HiddenOnlyBundle extends ArgBundle {
  const _HiddenOnlyBundle();

  static final _hidden = Arg.flag('hidden-only', help: 'Hidden', hide: true);

  @override
  String get title => 'Hidden options:';

  @override
  List<Arg<Object?>> get args => [_hidden];
}

class _VerboseOnlyBundle extends ArgBundle {
  const _VerboseOnlyBundle();

  static final _verboseOnly =
      Arg.flag('verbose-only', help: 'Verbose', verboseOnly: true);

  @override
  String get title => 'Verbose options:';

  @override
  List<Arg<Object?>> get args => [_verboseOnly];
}

class _CountingLeafBundle extends ArgBundle {
  int argsCalls = 0;
  int subBundlesCalls = 0;

  static final _opt = Arg.flag('counted', help: 'Counted option');

  @override
  List<Arg<Object?>> get args {
    argsCalls++;
    return [_opt];
  }

  @override
  List<ArgBundle> get subBundles {
    subBundlesCalls++;
    return const [];
  }
}

class _CountingParentBundle extends ArgBundle {
  _CountingParentBundle(this._leaf);

  final _CountingLeafBundle _leaf;
  int argsCalls = 0;
  int subBundlesCalls = 0;

  @override
  String get title => 'Counting parent:';

  @override
  List<Arg<Object?>> get args {
    argsCalls++;
    return const [];
  }

  @override
  List<ArgBundle> get subBundles {
    subBundlesCalls++;
    return [_leaf];
  }
}

class _FakeArgResults implements ArgResults {
  _FakeArgResults(this._values);

  final Map<String, Object?> _values;

  @override
  dynamic operator [](String name) => _values[name];

  @override
  bool wasParsed(String name) => _values.containsKey(name);

  @override
  Iterable<String> get options => _values.keys;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
