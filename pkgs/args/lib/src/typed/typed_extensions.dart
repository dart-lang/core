// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import '../arg_parser.dart';
import '../option.dart';
import 'arg.dart';
import 'arg_bundle.dart';

/// Extension on [ArgParser] to register and query [Arg] and [ArgBundle]
/// instances.
extension TypedArgParserExtension on ArgParser {
  /// Adds [arg] to this parser.
  ///
  /// Registration is idempotent: adding the same [Arg] instance again is a
  /// no-op, while a conflicting option with the same name throws an
  /// [ArgumentError].
  ///
  /// Pass `hide: true` to additionally hide this option from usage output even
  /// if `arg.hide` is `false`. Passing [help] overrides `arg.help` for this
  /// parser while preserving [Arg] identity.
  void addArg(
    Arg<Object?> arg, {
    bool hide = false,
    String? help,
  }) {
    addArgToParser(this, arg, hide: hide, help: help);
  }

  /// Adds each element of [args] to this parser.
  ///
  /// Pass `hide: true` to additionally hide all added options from usage
  /// output.
  void addArgs(
    Iterable<Arg<Object?>> args, {
    bool hide = false,
  }) {
    for (final arg in args) {
      addArgToParser(this, arg, hide: hide);
    }
  }

  /// Adds all [ArgBundle.args] and [ArgBundle.subBundles] of [bundle] to this
  /// parser.
  ///
  /// Registration is idempotent: any [Arg] already registered on this parser
  /// with the same instance is skipped, while a conflicting option with the
  /// same name throws an [ArgumentError].
  ///
  /// If `bundle.title` is non-null, a usage separator is added only when
  /// [bundle] (or an untitled descendant sub-bundle) contributes at least one
  /// unregistered option that will be visible in usage output, avoiding
  /// duplicate or orphaned section headers across diamond or hidden
  /// registrations.
  ///
  /// Pass `hide: true` to additionally hide all options registered by [bundle]
  /// and its sub-bundles (and suppress section headers).
  void addBundle(
    ArgBundle bundle, {
    bool hide = false,
  }) {
    addBundleToParser(this, bundle, hide: hide);
  }

  /// Adds each element of [bundles] to this parser.
  ///
  /// Pass `hide: true` to additionally hide all options registered by [bundles]
  /// (and suppress section headers).
  void addBundles(
    Iterable<ArgBundle> bundles, {
    bool hide = false,
  }) {
    for (final bundle in bundles) {
      addBundleToParser(this, bundle, hide: hide);
    }
  }

  /// Whether [arg] is registered on this parser.
  bool hasArg(Arg<Object?> arg) => isArgRegisteredOnParser(this, arg);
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
