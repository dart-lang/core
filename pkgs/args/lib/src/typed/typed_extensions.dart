// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import '../arg_parser.dart';
import '../option.dart';
import 'arg.dart';
import 'arg_bundle.dart';

/// Extension on [ArgParser] to register [Arg] and [ArgBundle] instances.
extension TypedArgParserExtension on ArgParser {
  /// Adds [arg] to this parser.
  void addArg(
    Arg<Object?> arg, {
    bool verboseHelp = false,
    bool? hide,
    String? help,
  }) {
    arg.addTo(this, verboseHelp: verboseHelp, hide: hide, help: help);
  }

  /// Adds [args] to this parser.
  void addArgs(
    Iterable<Arg<Object?>> args, {
    bool verboseHelp = false,
    bool? hide,
  }) {
    for (final arg in args) {
      arg.addTo(this, verboseHelp: verboseHelp, hide: hide);
    }
  }

  /// Registers [bundle] onto this parser.
  void registerBundle(
    ArgBundle bundle, {
    bool verboseHelp = false,
    bool? hide,
  }) {
    bundle.register(this, verboseHelp: verboseHelp, hide: hide);
  }

  /// Registers [bundles] onto this parser.
  void registerBundles(
    Iterable<ArgBundle> bundles, {
    bool verboseHelp = false,
    bool? hide,
  }) {
    for (final bundle in bundles) {
      bundle.register(this, verboseHelp: verboseHelp, hide: hide);
    }
  }
}

/// Extension on [Option] exposing its associated [Arg], if any, and copying
/// options across [ArgParser] instances.
extension TypedOptionExtension on Option {
  /// The [Arg] that registered this option, or `null` if it was registered
  /// imperatively via [ArgParser.addOption], [ArgParser.addFlag], or
  /// [ArgParser.addMultiOption].
  Arg<Object?>? get arg => argOf(this);

  /// Copies this option into [target], preserving any associated [Arg] and
  /// parse-time value validator.
  void copyTo(
    ArgParser target, {
    bool? hide,
    String? help,
  }) {
    final effectiveHide = hide ?? this.hide;
    final effectiveHelp = help ?? this.help;
    switch (type) {
      case OptionType.flag:
        target.addFlag(
          name,
          abbr: abbr,
          help: effectiveHelp,
          defaultsTo: defaultsTo as bool?,
          negatable: negatable ?? true,
          callback: callback as void Function(bool)?,
          hide: effectiveHide,
          hideNegatedUsage: hideNegatedUsage ?? false,
          aliases: aliases,
        );
      case OptionType.single:
        target.addOption(
          name,
          abbr: abbr,
          help: effectiveHelp,
          valueHelp: valueHelp,
          allowed: allowed,
          allowedHelp: allowedHelp,
          defaultsTo: defaultsTo as String?,
          callback: callback as void Function(String?)?,
          mandatory: mandatory,
          hide: effectiveHide,
          aliases: aliases,
        );
      case OptionType.multiple:
        final multiDefaults = switch (defaultsTo) {
          final Iterable<String> values => values,
          final Iterable<Object?> values => [
              for (final item in values) item as String,
            ],
          _ => null,
        };
        target.addMultiOption(
          name,
          abbr: abbr,
          help: effectiveHelp,
          valueHelp: valueHelp,
          allowed: allowed,
          allowedHelp: allowedHelp,
          defaultsTo: multiDefaults,
          callback: callback as void Function(List<String>)?,
          splitCommas: splitCommas,
          hide: effectiveHide,
          aliases: aliases,
        );
    }
    if (target.options[name] case final copiedOption?) {
      if (argOf(this) case final existingArg?) {
        setArgOf(copiedOption, existingArg);
      }
      if (validatorOf(this) case final existingValidator?) {
        setValidatorOf(copiedOption, existingValidator);
      }
    }
  }
}
