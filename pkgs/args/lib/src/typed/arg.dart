// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import '../arg_parser.dart';
import '../arg_results.dart';
import '../option.dart';
import 'cli_enum.dart';

final _optionArgs = Expando<Arg<Object?>>('args.optionArg');

/// The typed [Arg] associated with [option], if any.
Arg<Object?>? argOf(Option option) => _optionArgs[option];

/// Associates [arg] with [option].
void setArgOf(Option option, Arg<Object?> arg) {
  _optionArgs[option] = arg;
}

/// Typed specification for a command-line option or flag whose parsed value has
/// type [T].
///
/// Instances are created with one of the static factory methods and refined
/// with compile-time-checked fluent chaining:
///
/// ```dart
/// final config = Arg.string('config', help: '...');
/// config.value(results); // String?
///
/// final target = Arg.string('target', help: '...')
///     .withDefault('lib/main.dart');
/// target.value(results); // String
///
/// final port = Arg.integer('port', help: '...').required();
/// port.value(results); // int
///
/// final packages = Arg.string('packages', help: '...')
///     .convert(Uri.parse);
/// packages.value(results); // Uri?
/// ```
///
/// - [flag] creates a [FlagArg] (`bool`, defaulting to `false`). Chain
///   [FlagArg.withDefault] to default to `true`, or [FlagArg.nullable] for a
///   tri-state `bool?` flag.
/// - [string], [integer], and [oneOf] create [SingleArg] instances (`T?`).
///   Chain [SingleArg.convert] to convert values, then optionally
///   [SingleArg.withDefault] or [SingleArg.required] to make them non-nullable.
/// - [multi] and [manyOf] create [MultiArg] instances (`List<E>`). Chain
///   [MultiArg.convertEach] to convert elements and optionally
///   [MultiArg.withDefault] to provide a default list.
///
/// When chaining `withDefault` on a converted custom non-enum type, default
/// values are rendered in usage output using `format` (if provided to
/// [SingleArg.convert] or [MultiArg.convertEach]) or `toString()` otherwise;
/// override `toString()` or pass `format` so usage output remains readable and
/// stable under AOT obfuscation.
///
/// An [Arg] is the identity key used to read its value, so each instance must
/// be stored in a top-level, `static final`, or held `final` field — never
/// allocated inside a getter — and that same instance must be used for both
/// registration and lookup.
final class Arg<T> {
  Arg._({
    required this.name,
    required this.help,
    required OptionType type,
    required T Function(Object raw) fromParser,
    required Object? Function(String raw)? element,
    required String Function(Object? value) format,
    required this.defaultsTo,
    required Object? parserDefault,
    required this.mandatory,
    required bool validates,
    required this.abbr,
    required List<String> aliases,
    required this.valueHelp,
    required List<String>? allowed,
    required Map<String, String>? allowedHelp,
    required this.hide,
    required this.verboseOnly,
    required this.negatable,
    required this.hideNegatedUsage,
    required this.splitCommas,
  })  : aliases = List.unmodifiable(aliases),
        allowed = allowed == null ? null : List.unmodifiable(allowed),
        allowedHelp =
            allowedHelp == null ? null : Map.unmodifiable(allowedHelp),
        _type = type,
        _fromParser = fromParser,
        _element = element,
        _format = format,
        _parserDefault = parserDefault,
        _validates = validates;

  /// A boolean flag that defaults to `false`.
  ///
  /// Chain [FlagArg.withDefault] for a flag that defaults to on,
  /// [FlagArg.nullable] for a tri-state (`bool?`) flag, or read with
  /// [valueIfParsed] to distinguish an omitted flag from an explicit `--flag`
  /// or `--no-flag`.
  static FlagArg flag(
    String name, {
    required String help,
    String? abbr,
    List<String> aliases = const [],
    bool negatable = true,
    bool hideNegatedUsage = false,
    bool hide = false,
    bool verboseOnly = false,
  }) =>
      FlagArg._(
        name: name,
        help: help,
        abbr: abbr,
        aliases: aliases,
        hide: hide,
        verboseOnly: verboseOnly,
        negatable: negatable,
        hideNegatedUsage: hideNegatedUsage,
      );

  /// A single-value string option.
  static SingleArg<String> string(
    String name, {
    required String help,
    String? abbr,
    List<String> aliases = const [],
    String? valueHelp,
    List<String>? allowed,
    Map<String, String>? allowedHelp,
    bool hide = false,
    bool verboseOnly = false,
  }) =>
      _single(
        name,
        help: help,
        element: (raw) => raw,
        format: _toString,
        validates: false,
        abbr: abbr,
        aliases: aliases,
        valueHelp: valueHelp,
        allowed: allowed,
        allowedHelp: allowedHelp,
        hide: hide,
        verboseOnly: verboseOnly,
      );

  /// A single-value integer option.
  ///
  /// Values that are not valid integers are rejected when arguments are parsed.
  static SingleArg<int> integer(
    String name, {
    required String help,
    String? abbr,
    List<String> aliases = const [],
    String? valueHelp,
    List<int>? allowed,
    Map<int, String>? allowedHelp,
    bool hide = false,
    bool verboseOnly = false,
  }) =>
      _single(
        name,
        help: help,
        element: (raw) =>
            int.tryParse(raw) ?? (throw _InvalidIntegerException(name, raw)),
        format: _toString,
        validates: true,
        abbr: abbr,
        aliases: aliases,
        valueHelp: valueHelp,
        allowed: allowed == null ? null : [for (final v in allowed) '$v'],
        allowedHelp: allowedHelp == null
            ? null
            : {
                for (final MapEntry(:key, :value) in allowedHelp.entries)
                  '$key': value,
              },
        hide: hide,
        verboseOnly: verboseOnly,
      );

  /// A single-value option that selects one of the enum [values].
  ///
  /// The allowed command-line strings are the result of [nameMapper] if passed,
  /// [CliEnum.cliName] for enums that implement [CliEnum] (which also provides
  /// per-value help), and the enum value's `name` otherwise.
  static SingleArg<E> oneOf<E extends Enum>(
    String name,
    List<E> values, {
    required String help,
    String Function(E value)? nameMapper,
    String? abbr,
    List<String> aliases = const [],
    String? valueHelp,
    Map<String, String>? allowedHelp,
    bool hide = false,
    bool verboseOnly = false,
  }) {
    final formatName = _enumFormatName(nameMapper);
    final parseElement = _enumElementParser(name, values, formatName);

    return _single(
      name,
      help: help,
      element: parseElement,
      format: (value) => formatName(value as E),
      validates: false,
      abbr: abbr,
      aliases: aliases,
      valueHelp: valueHelp,
      allowed: [for (final value in values) formatName(value)],
      allowedHelp: allowedHelp ?? _enumAllowedHelp(values, formatName),
      hide: hide,
      verboseOnly: verboseOnly,
    );
  }

  /// A multi-value option that selects zero or more of the enum [values].
  ///
  /// Defaults to an empty unmodifiable list. The allowed command-line strings
  /// are the result of [nameMapper] if passed, [CliEnum.cliName] for enums that
  /// implement [CliEnum] (which also provides per-value help), and the enum
  /// value's `name` otherwise.
  static MultiArg<E> manyOf<E extends Enum>(
    String name,
    List<E> values, {
    required String help,
    String Function(E value)? nameMapper,
    String? abbr,
    List<String> aliases = const [],
    String? valueHelp,
    Map<String, String>? allowedHelp,
    bool splitCommas = true,
    bool hide = false,
    bool verboseOnly = false,
  }) {
    final formatName = _enumFormatName(nameMapper);
    final parseElement = _enumElementParser(name, values, formatName);

    return MultiArg._(
      name: name,
      help: help,
      fromParser: (raw) => List<E>.unmodifiable([
        for (final item in raw as List<Object?>) parseElement(item as String),
      ]),
      element: parseElement,
      format: (value) => formatName(value as E),
      validates: false,
      abbr: abbr,
      aliases: aliases,
      valueHelp: valueHelp,
      allowed: [for (final value in values) formatName(value)],
      allowedHelp: allowedHelp ?? _enumAllowedHelp(values, formatName),
      hide: hide,
      verboseOnly: verboseOnly,
      splitCommas: splitCommas,
    );
  }

  /// A multi-value string option, which defaults to an empty unmodifiable list.
  static MultiArg<String> multi(
    String name, {
    required String help,
    String? abbr,
    List<String> aliases = const [],
    String? valueHelp,
    List<String>? allowed,
    Map<String, String>? allowedHelp,
    bool splitCommas = true,
    bool hide = false,
    bool verboseOnly = false,
  }) =>
      MultiArg._(
        name: name,
        help: help,
        fromParser: (raw) => List<String>.unmodifiable([
          for (final item in raw as List<Object?>) item as String,
        ]),
        element: (raw) => raw,
        format: _toString,
        validates: false,
        abbr: abbr,
        aliases: aliases,
        valueHelp: valueHelp,
        allowed: allowed,
        allowedHelp: allowedHelp,
        hide: hide,
        verboseOnly: verboseOnly,
        splitCommas: splitCommas,
      );

  static SingleArg<V> _single<V extends Object>(
    String name, {
    required String help,
    required V Function(String raw) element,
    required String Function(Object? value) format,
    required bool validates,
    required String? abbr,
    required List<String> aliases,
    required String? valueHelp,
    required List<String>? allowed,
    required Map<String, String>? allowedHelp,
    required bool hide,
    required bool verboseOnly,
  }) =>
      SingleArg._(
        name: name,
        help: help,
        fromParser: (raw) => element(raw as String),
        element: element,
        format: format,
        validates: validates,
        abbr: abbr,
        aliases: aliases,
        valueHelp: valueHelp,
        allowed: allowed,
        allowedHelp: allowedHelp,
        hide: hide,
        verboseOnly: verboseOnly,
      );

  static String Function(E) _enumFormatName<E extends Enum>(
    String Function(E value)? nameMapper,
  ) =>
      (value) {
        if (nameMapper != null) return nameMapper(value);
        if (value case final CliEnum cliEnum) return cliEnum.cliName;
        return value.name;
      };

  static E Function(String) _enumElementParser<E extends Enum>(
    String name,
    List<E> values,
    String Function(E) formatName,
  ) =>
      (raw) {
        for (final value in values) {
          if (formatName(value) == raw) return value;
        }
        throw _ArgFormatException(
          'Invalid enum value for option "--$name"',
          raw,
        );
      };

  static Map<String, String>? _enumAllowedHelp<E extends Enum>(
    List<E> values,
    String Function(E) formatName,
  ) {
    final help = {
      for (final value in values)
        if (value case final CliEnum cliEnum)
          formatName(value): cliEnum.helpText,
    };
    return help.isEmpty ? null : help;
  }

  static String _toString(Object? value) => value.toString();

  static bool _asBool(Object raw) => raw as bool;

  static const _identityHint =
      'Hint: Arg instances are compared by identity. Store each '
      'Arg in a top-level, static final, or held final field (and '
      'reuse a single ArgBundle instance if it holds instance-field '
      'args) rather than allocating new Arg instances inside a getter.';

  /// The CLI option name without leading dashes.
  final String name;

  /// The help text displayed in usage output.
  final String help;

  /// An optional single-character abbreviation.
  final String? abbr;

  /// Alternative names for this option or flag.
  final List<String> aliases;

  /// An optional label displayed in usage output to represent the value.
  final String? valueHelp;

  /// The default value returned when this option is omitted on the command
  /// line.
  ///
  /// This is only `null` if [T] is nullable or the option is [mandatory].
  final T? defaultsTo;

  /// An optional list of allowed CLI string values.
  final List<String>? allowed;

  /// An optional map from values in [allowed] to usage descriptions.
  final Map<String, String>? allowedHelp;

  /// Whether this option is required on the command line.
  final bool mandatory;

  /// Whether to hide this option from usage output by default.
  final bool hide;

  /// Whether to hide this option from usage output unless `verboseHelp: true`
  /// is passed to [addTo].
  final bool verboseOnly;

  /// Whether this flag can be negated with a `--no-` prefix.
  final bool negatable;

  /// Whether to omit negation from usage documentation when [negatable] is
  /// `true`.
  final bool hideNegatedUsage;

  /// Whether comma-separated values of a multi-value option are split into
  /// multiple entries.
  final bool splitCommas;

  final OptionType _type;

  /// Converts the value produced by the parser (a `bool`, `String`, or
  /// `List<String>` depending on [_type]) into a [T].
  final T Function(Object raw) _fromParser;

  /// Converts a single command-line string for non-flag options.
  ///
  /// Throws a [FormatException] if the string is invalid.
  final Object? Function(String raw)? _element;

  /// Formats a default value (or an element of it for multi-value options) for
  /// usage output.
  final String Function(Object? value) _format;

  /// The default as registered on the parser: a `bool`, `String`, or
  /// `List<String>` depending on [_type].
  final Object? _parserDefault;

  /// Whether [_element] is run when arguments are parsed.
  final bool _validates;

  /// Registers this option with [parser], retaining [Arg] identity on the
  /// created [Option] so duplicate registrations of the same [Arg] instance are
  /// idempotent and conflicting instances throw an [ArgumentError].
  ///
  /// When [verboseHelp] is `false`, options with [verboseOnly] set to `true`
  /// are hidden from usage output. Passing [hide] or [help] overrides this
  /// [Arg]'s default visibility or help text for [parser] while preserving
  /// [Arg] identity.
  void addTo(
    ArgParser parser, {
    bool verboseHelp = false,
    bool? hide,
    String? help,
  }) {
    if (_isAlreadyRegistered(parser)) return;
    final effectiveHelp = help ?? this.help;
    final effectiveHide = hide ?? (this.hide || (verboseOnly && !verboseHelp));

    if (_type == OptionType.flag) {
      parser.addFlag(
        name,
        abbr: abbr,
        aliases: aliases,
        help: effectiveHelp,
        defaultsTo: _parserDefault as bool?,
        negatable: negatable,
        hideNegatedUsage: hideNegatedUsage,
        hide: effectiveHide,
      );
    } else if (_type == OptionType.single) {
      parser.addOption(
        name,
        abbr: abbr,
        aliases: aliases,
        help: effectiveHelp,
        valueHelp: valueHelp,
        defaultsTo: _parserDefault as String?,
        allowed: allowed,
        allowedHelp: allowedHelp,
        mandatory: mandatory,
        hide: effectiveHide,
      );
    } else {
      parser.addMultiOption(
        name,
        abbr: abbr,
        aliases: aliases,
        help: effectiveHelp,
        valueHelp: valueHelp,
        defaultsTo: _parserDefault as List<String>?,
        allowed: allowed,
        allowedHelp: allowedHelp,
        splitCommas: splitCommas,
        hide: effectiveHide,
      );
    }
    if (parser.options[name] case final option?) {
      setArgOf(option, this);
      setValidatorOf(option, _validates ? _validate : null);
    }
  }

  /// The parsed or default value for this option in [results].
  ///
  /// Throws an [ArgumentError] if this [Arg] was not registered on
  /// [results]'s parser.
  ///
  /// Throws a [StateError] if this option is [mandatory] and was omitted (for
  /// example, when `--help` bypassed mandatory option validation).
  ///
  /// Throws a [FormatException] if [results] contains an unvalidated value that
  /// fails conversion (for example, from a fake `ArgResults`). Non-
  /// [FormatException] errors thrown by a converter escape both
  /// `ArgParser.parse` and reads directly.
  T value(ArgResults results) {
    _checkRegistered(results);
    return _readValue(results);
  }

  /// The parsed value for this option in [results], or [defaultsTo] if this
  /// [Arg] was not registered on [results]'s parser.
  ///
  /// Throws an [ArgumentError] if a different [Arg] instance with identical
  /// metadata is registered under [name] on [results]'s parser, so parsed CLI
  /// values are never silently ignored.
  ///
  /// Throws a [StateError] if this option is [mandatory] and was omitted, or a
  /// [FormatException] if [results] contains an unvalidated value that fails
  /// conversion. Non-[FormatException] errors thrown by a converter escape
  /// `ArgParser.parse` and reads directly.
  T valueOrDefault(ArgResults results) {
    if (_isRegisteredIn(results)) return _readValue(results);
    final parser = parserOf(results);
    if (parser != null) {
      if (parser.options[name] case final option?) {
        final existing = argOf(option);
        if (existing != null && _hasMatchingMetadata(existing)) {
          throw ArgumentError(
            'Option "--$name" was registered with a different '
            'Arg instance that has identical metadata, so '
            'valueOrDefault() would ignore parsed CLI values.\n'
            '$_identityHint',
          );
        }
      }
    }
    return _defaultResult;
  }

  /// The parsed value for this option in [results] if it was explicitly passed
  /// on the command line, or `null` if it was omitted (ignoring [defaultsTo]).
  ///
  /// This allows tri-state reads of any option (including flags: `--foo`,
  /// `--no-foo`, or omitted).
  ///
  /// Throws an [ArgumentError] if this [Arg] was not registered on
  /// [results]'s parser, or a [FormatException] if [results] contains an
  /// unvalidated value that fails conversion. Non-[FormatException] errors
  /// thrown by a converter escape `ArgParser.parse` and reads directly.
  T? valueIfParsed(ArgResults results) =>
      wasParsed(results) ? _readValue(results) : null;

  /// Whether this option was explicitly parsed from an argument in [results].
  ///
  /// Throws an [ArgumentError] if this [Arg] was not registered on
  /// [results]'s parser.
  bool wasParsed(ArgResults results) {
    _checkRegistered(results);
    return results.wasParsed(name);
  }

  /// Whether this [Arg] is registered on [results]'s parser.
  bool isRegistered(ArgResults results) => _isRegisteredIn(results);

  /// Whether this [Arg] is registered on [parser].
  bool isRegisteredOnParser(ArgParser parser) {
    final option = parser.options[name];
    if (option == null) return false;
    if (argOf(option) case final existing?) {
      return identical(existing, this);
    }
    // Fallback for parsers cloned imperatively via addFlag/addOption/
    // addMultiOption (where no option on [parser] carries an Arg) when
    // metadata matches.
    return option.type == _type &&
        option.help == help &&
        (option.isMultiple || option.defaultsTo == _parserDefault) &&
        parser.options.values.every((opt) => argOf(opt) == null);
  }

  @override
  String toString() => 'Arg<$T>(--$name)';

  T _readValue(ArgResults results) {
    final raw = results[name];
    // When the option was omitted, the parser returns the registered default
    // (a string for single-value options), so use the typed default instead
    // of converting it again.
    if (raw == null || !results.wasParsed(name)) return _defaultResult;
    try {
      return _fromParser(raw as Object);
    } on _ArgFormatException {
      rethrow;
    } on FormatException catch (e) {
      final detail = e.message.isEmpty ? '' : ': ${e.message}';
      throw FormatException(
        'Invalid value for option "--$name"$detail',
        e.source ?? raw,
        e.offset,
      );
    }
  }

  T get _defaultResult {
    final value = defaultsTo;
    if (value is T) return value;
    throw StateError('Mandatory option "--$name" has no default value.');
  }

  String? _validate(String value, String arg) {
    try {
      _element!(value);
      return null;
    } on _InvalidIntegerException {
      return 'Invalid integer value "$value" for option "$arg".';
    } on FormatException catch (e) {
      if (e.message.isEmpty) {
        return 'Invalid value "$value" for option "$arg".';
      }
      return 'Invalid value "$value" for option "$arg": ${e.message}';
    }
  }

  bool _isRegisteredIn(ArgResults results) => switch (parserOf(results)) {
        final parser? => isRegisteredOnParser(parser),
        null => true,
      };

  bool _hasMatchingMetadata(Arg<Object?> other) =>
      runtimeType == other.runtimeType &&
      _type == other._type &&
      help == other.help &&
      _parserDefaultsEqual(_parserDefault, other._parserDefault);

  static bool _parserDefaultsEqual(Object? a, Object? b) {
    if (a == b) return true;
    if (a is List<Object?> && b is List<Object?>) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
      return true;
    }
    return false;
  }

  void _checkRegistered(ArgResults results) {
    if (_isRegisteredIn(results)) return;
    final parser = parserOf(results);
    if (parser != null && parser.options.containsKey(name)) {
      final existing = argOf(parser.options[name]!);
      if (existing != null && _hasMatchingMetadata(existing)) {
        throw ArgumentError(
          'Option "--$name" was registered with a different Arg '
          'instance that has identical metadata.\n'
          '$_identityHint',
        );
      }
      throw ArgumentError(
        'Option "--$name" was not registered using this Arg.',
      );
    }
    throw ArgumentError('Could not find an option named "--$name".');
  }

  bool _isAlreadyRegistered(ArgParser parser) {
    if (parser.options[name] case final existingOption?) {
      final existing = argOf(existingOption);
      if (identical(existing, this)) return true;
      final existingInfo = existing != null
          ? 'Arg (help: "${existing.help}")'
          : 'imperative option';
      final hint = existing != null && _hasMatchingMetadata(existing)
          ? '\n$_identityHint'
          : '';
      throw ArgumentError(
        'Conflicting Arg registered for "$name"!\n'
        'Existing: $existingInfo\n'
        'New: Arg (help: "$help")$hint',
      );
    }
    return false;
  }

  Arg<R> _copy<R>({
    required R Function(Object raw) fromParser,
    required Object? Function(String raw)? element,
    required String Function(Object? value) format,
    required R? defaultsTo,
    required Object? parserDefault,
    required bool mandatory,
    required bool validates,
  }) =>
      Arg._(
        name: name,
        help: help,
        type: _type,
        fromParser: fromParser,
        element: element,
        format: format,
        defaultsTo: defaultsTo,
        parserDefault: parserDefault,
        mandatory: mandatory,
        validates: validates,
        abbr: abbr,
        aliases: aliases,
        valueHelp: valueHelp,
        allowed: allowed,
        allowedHelp: allowedHelp,
        hide: hide,
        verboseOnly: verboseOnly,
        negatable: negatable,
        hideNegatedUsage: hideNegatedUsage,
        splitCommas: splitCommas,
      );
}

/// A nullable single-value [Arg] that can still be refined with [convert],
/// [withDefault], or [required].
final class SingleArg<T extends Object> extends Arg<T?> {
  SingleArg._({
    required super.name,
    required super.help,
    required super.fromParser,
    required super.element,
    required super.format,
    required super.validates,
    required super.abbr,
    required super.aliases,
    required super.valueHelp,
    required super.allowed,
    required super.allowedHelp,
    required super.hide,
    required super.verboseOnly,
  }) : super._(
          type: OptionType.single,
          defaultsTo: null,
          parserDefault: null,
          mandatory: false,
          negatable: false,
          hideNegatedUsage: false,
          splitCommas: false,
        );

  /// An [Arg] that returns [value] when this option is omitted on the command
  /// line.
  ///
  /// Formats [value] for usage output using the `format` callback from
  /// [convert] if set, or `toString()` otherwise.
  Arg<T> withDefault(T value) {
    final fromParser = _fromParser;
    return _copy(
      fromParser: (raw) => fromParser(raw) as T,
      element: _element,
      format: _format,
      defaultsTo: value,
      parserDefault: _format(value),
      mandatory: false,
      validates: _validates,
    );
  }

  /// An [Arg] that must be passed on the command line.
  ///
  /// Parsing arguments fails with an `ArgParserException` if the option is
  /// omitted (unless `--help` is passed).
  Arg<T> required() {
    final fromParser = _fromParser;
    return _copy(
      fromParser: (raw) => fromParser(raw) as T,
      element: _element,
      format: _format,
      defaultsTo: null,
      parserDefault: null,
      mandatory: true,
      validates: _validates,
    );
  }

  /// An [Arg] whose parsed value is converted with [converter].
  ///
  /// [converter] runs both during argument parsing (where a [FormatException]
  /// fails parsing with an `ArgParserException`; other errors escape directly)
  /// and on each [value] read, so [converter] must be pure and inexpensive.
  ///
  /// Pass [format] to customize how a default supplied via [withDefault] is
  /// rendered in usage output.
  SingleArg<R> convert<R extends Object>(
    R Function(T value) converter, {
    String Function(R value)? format,
  }) {
    final element = _element!;
    R next(String raw) => converter(element(raw) as T);
    return SingleArg._(
      name: name,
      help: help,
      fromParser: (raw) => next(raw as String),
      element: next,
      format: format == null ? Arg._toString : (value) => format(value as R),
      validates: true,
      abbr: abbr,
      aliases: aliases,
      valueHelp: valueHelp,
      allowed: allowed,
      allowedHelp: allowedHelp,
      hide: hide,
      verboseOnly: verboseOnly,
    );
  }
}

/// A boolean flag [Arg] (defaulting to `false`) that can still be refined with
/// [withDefault] or [nullable].
final class FlagArg extends Arg<bool> {
  FlagArg._({
    required super.name,
    required super.help,
    required super.abbr,
    required super.aliases,
    required super.hide,
    required super.verboseOnly,
    required super.negatable,
    required super.hideNegatedUsage,
  }) : super._(
          type: OptionType.flag,
          fromParser: Arg._asBool,
          element: null,
          format: Arg._toString,
          defaultsTo: false,
          parserDefault: false,
          mandatory: false,
          validates: false,
          valueHelp: null,
          allowed: null,
          allowedHelp: null,
          splitCommas: false,
        );

  /// An [Arg] whose default value when omitted is [value].
  Arg<bool> withDefault(bool value) => _copy(
        fromParser: _fromParser,
        element: null,
        format: _format,
        defaultsTo: value,
        parserDefault: value,
        mandatory: false,
        validates: false,
      );

  /// A tri-state (`bool?`) flag [Arg] with no default value.
  ///
  /// When omitted on the command line, [value] returns `null` and the
  /// underlying [ArgParser] flag is registered with `defaultsTo: null`.
  Arg<bool?> nullable() => _copy<bool?>(
        fromParser: Arg._asBool,
        element: null,
        format: _format,
        defaultsTo: null,
        parserDefault: null,
        mandatory: false,
        validates: false,
      );
}

/// A multi-value [Arg] (defaulting to an empty unmodifiable list) that can
/// still be refined with [convertEach] or [withDefault].
final class MultiArg<E extends Object> extends Arg<List<E>> {
  MultiArg._({
    required super.name,
    required super.help,
    required super.fromParser,
    required super.element,
    required super.format,
    required super.validates,
    required super.abbr,
    required super.aliases,
    required super.valueHelp,
    required super.allowed,
    required super.allowedHelp,
    required super.hide,
    required super.verboseOnly,
    required super.splitCommas,
  }) : super._(
          type: OptionType.multiple,
          defaultsTo: List<E>.unmodifiable(const <Never>[]),
          parserDefault: const <String>[],
          mandatory: false,
          negatable: false,
          hideNegatedUsage: false,
        );

  /// An [Arg] in which each parsed value is converted with [converter].
  ///
  /// [converter] runs both during argument parsing (where a [FormatException]
  /// fails parsing with an `ArgParserException`; other errors escape directly)
  /// and on each [value] read, so [converter] must be pure and inexpensive.
  ///
  /// Pass [format] to customize how default elements supplied via [withDefault]
  /// are rendered in usage output.
  MultiArg<R> convertEach<R extends Object>(
    R Function(E value) converter, {
    String Function(R value)? format,
  }) {
    final element = _element!;
    R next(String raw) => converter(element(raw) as E);
    return MultiArg._(
      name: name,
      help: help,
      fromParser: (raw) => List<R>.unmodifiable(
        (raw as List<Object?>).map((item) => next(item as String)),
      ),
      element: next,
      format: format == null ? Arg._toString : (value) => format(value as R),
      validates: true,
      abbr: abbr,
      aliases: aliases,
      valueHelp: valueHelp,
      allowed: allowed,
      allowedHelp: allowedHelp,
      hide: hide,
      verboseOnly: verboseOnly,
      splitCommas: splitCommas,
    );
  }

  /// An [Arg] that returns an unmodifiable copy of [value] when this option
  /// is omitted on the command line.
  ///
  /// Formats each element for usage output using the `format` callback from
  /// [convertEach] if set, or `toString()` otherwise.
  Arg<List<E>> withDefault(List<E> value) {
    final unmodifiable = List<E>.unmodifiable(value);
    final format = _format;
    final parserDefault = List<String>.unmodifiable([
      for (final item in unmodifiable) format(item),
    ]);
    return _copy(
      fromParser: _fromParser,
      element: _element,
      format: format,
      defaultsTo: unmodifiable,
      parserDefault: parserDefault,
      mandatory: false,
      validates: _validates,
    );
  }
}

base class _ArgFormatException implements FormatException {
  const _ArgFormatException(this.message, this.source);

  @override
  final String message;

  @override
  final String source;

  @override
  int? get offset => null;

  @override
  String toString() => 'FormatException: $message ($source)';
}

final class _InvalidIntegerException extends _ArgFormatException {
  const _InvalidIntegerException(String name, String source)
      : super('Invalid integer value for option "--$name"', source);
}
