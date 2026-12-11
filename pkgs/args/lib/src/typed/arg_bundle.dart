// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import '../arg_parser.dart';
import '../arg_results.dart';
import 'arg.dart';

/// A reusable group of [Arg] instances and nested [subBundles] that register
/// onto an [ArgParser].
///
/// Because [Arg] instances are matched by identity, store them in top-level,
/// `static final`, or held `final` fields rather than allocating fresh
/// instances inside an [args] getter. Subclasses whose [args] reference
/// `static final` or top-level [Arg] instances can still define `const`
/// constructors.
abstract class ArgBundle {
  const ArgBundle();

  /// An optional section header displayed above this bundle's options in
  /// `--help` usage output.
  String? get title => null;

  /// The [Arg] instances contained in this bundle.
  List<Arg<Object?>> get args => const [];

  /// Child bundles composed inside this bundle.
  List<ArgBundle> get subBundles => const [];

  /// Registers all [args] and [subBundles] onto [parser].
  ///
  /// Registration is idempotent: any [Arg] already registered on [parser] with
  /// the same instance is skipped, while a conflicting option with the same
  /// name throws an [ArgumentError].
  ///
  /// If [title] is non-null, a usage separator is added only when this bundle
  /// (or an untitled descendant sub-bundle) contributes at least one
  /// unregistered option that will be visible in usage output, avoiding
  /// duplicate or orphaned section headers across diamond or hidden
  /// registrations.
  ///
  /// [verboseHelp] and [hide] are forwarded to each registered [Arg] and
  /// [subBundles] entry.
  void register(
    ArgParser parser, {
    bool verboseHelp = false,
    bool? hide,
  }) {
    _BundleSnapshot._from(this)._register(
      parser,
      verboseHelp: verboseHelp,
      hide: hide,
    );
  }
}

final class _BundleSnapshot {
  _BundleSnapshot._from(ArgBundle bundle)
      : title = bundle.title,
        args = bundle.args,
        subBundles = [
          for (final sub in bundle.subBundles) _BundleSnapshot._from(sub),
        ];

  final String? title;
  final List<Arg<Object?>> args;
  final List<_BundleSnapshot> subBundles;

  void _register(
    ArgParser parser, {
    required bool verboseHelp,
    required bool? hide,
  }) {
    if (title case final header?
        when _hasVisibleUnregistered(
          parser,
          verboseHelp: verboseHelp,
          hide: hide,
        )) {
      parser.addSeparator(header);
    }
    for (final arg in args) {
      arg.addTo(parser, verboseHelp: verboseHelp, hide: hide);
    }
    for (final subBundle in subBundles) {
      subBundle._register(parser, verboseHelp: verboseHelp, hide: hide);
    }
  }

  bool _hasVisibleUnregistered(
    ArgParser parser, {
    required bool verboseHelp,
    required bool? hide,
  }) {
    if (hide == true) return false;
    for (final arg in args) {
      if (arg.isRegisteredOnParser(parser)) continue;
      final effectiveHide =
          hide ?? (arg.hide || (arg.verboseOnly && !verboseHelp));
      if (!effectiveHide) return true;
    }
    for (final subBundle in subBundles) {
      if (subBundle.title != null) continue;
      if (subBundle._hasVisibleUnregistered(
        parser,
        verboseHelp: verboseHelp,
        hide: hide,
      )) {
        return true;
      }
    }
    return false;
  }
}

/// An [ArgBundle] that parses its registered options from [ArgResults] into a
/// typed value [T].
abstract class ValueArgBundle<T> extends ArgBundle {
  const ValueArgBundle();

  /// Parses the registered options in [results] into an instance of [T].
  T parse(ArgResults results);
}
