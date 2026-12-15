// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import '../arg_parser.dart';
import 'arg.dart';

/// A reusable group of [Arg] instances and nested [subBundles] that can be
/// added to an [ArgParser] via `ArgParser.addBundle` or `ArgParser.addBundles`.
///
/// ```dart
/// final targetBundle = ArgBundle(
///   title: 'Target options:',
///   args: [targetOption, modeOption],
/// );
/// ```
final class ArgBundle {
  /// Creates a bundle with an optional usage section [title], [args], and
  /// nested [subBundles].
  ArgBundle({
    this.title,
    Iterable<Arg<Object?>> args = const [],
    Iterable<ArgBundle> subBundles = const [],
  })  : args = List.unmodifiable(args),
        subBundles = List.unmodifiable(subBundles);

  /// An optional section header displayed above this bundle's options in
  /// `--help` usage output.
  final String? title;

  /// The [Arg] instances contained in this bundle.
  final List<Arg<Object?>> args;

  /// Child bundles composed inside this bundle.
  final List<ArgBundle> subBundles;
}

/// Registers all [ArgBundle.args] and [ArgBundle.subBundles] of [bundle] onto
/// [parser].
void addBundleToParser(
  ArgParser parser,
  ArgBundle bundle, {
  bool hide = false,
}) {
  if (bundle.title case final header?
      when _hasVisibleUnregistered(parser, bundle, hide: hide)) {
    parser.addSeparator(header);
  }
  for (final arg in bundle.args) {
    addArgToParser(parser, arg, hide: hide);
  }
  for (final subBundle in bundle.subBundles) {
    addBundleToParser(parser, subBundle, hide: hide);
  }
}

bool _hasVisibleUnregistered(
  ArgParser parser,
  ArgBundle bundle, {
  required bool hide,
}) {
  if (hide) return false;
  for (final arg in bundle.args) {
    if (isArgRegisteredOnParser(parser, arg)) continue;
    if (!arg.hide) return true;
  }
  for (final subBundle in bundle.subBundles) {
    if (subBundle.title != null) continue;
    if (_hasVisibleUnregistered(parser, subBundle, hide: hide)) {
      return true;
    }
  }
  return false;
}
