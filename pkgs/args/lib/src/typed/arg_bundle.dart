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
  void register(
    ArgParser parser, {
    bool verboseHelp = false,
    bool? hide,
  }) {
    final args = this.args;
    final subBundles = this.subBundles;
    if (title case final header?
        when _hasUnregistered(parser, args, subBundles)) {
      parser.addSeparator(header);
    }
    for (final arg in args) {
      arg.addTo(parser, verboseHelp: verboseHelp, hide: hide);
    }
    for (final subBundle in subBundles) {
      subBundle.register(parser, verboseHelp: verboseHelp, hide: hide);
    }
  }

  static bool _hasUnregistered(
    ArgParser parser,
    List<Arg<Object?>> args,
    List<ArgBundle> subBundles,
  ) =>
      args.any((a) => !a.isRegisteredOnParser(parser)) ||
      subBundles.any(
        (subBundle) =>
            _hasUnregistered(parser, subBundle.args, subBundle.subBundles),
      );
}

/// An [ArgBundle] that parses its registered options from [ArgResults] into a
/// typed value [T].
abstract class ValueArgBundle<T> extends ArgBundle {
  const ValueArgBundle();

  /// Parses the registered options in [results] into an instance of [T].
  T parse(ArgResults results);
}
