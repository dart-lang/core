// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// Typed command-line option specifications and reusable option bundles layered
/// on top of `package:args/args.dart`.
///
/// Define options with `Arg` factories (`Arg.flag`, `Arg.string`,
/// `Arg.integer`, `Arg.oneOf`, `Arg.multi`, `Arg.manyOf`), refine them with
/// fluent chaining (`convert`, `convertEach`, `withDefault`, `required`,
/// `nullable`), register them onto an `ArgParser` via
/// `TypedArgParserExtension` or `ArgBundle`, and read typed values from
/// `ArgResults` using `Arg.value`, `Arg.valueOrDefault`, or
/// `Arg.valueIfParsed`.
library;

export 'src/typed/arg.dart' show Arg, FlagArg, MultiArg, SingleArg;
export 'src/typed/arg_bundle.dart' show ArgBundle, ValueArgBundle;
export 'src/typed/cli_enum.dart' show CliEnum;
export 'src/typed/typed_extensions.dart'
    show TypedArgParserExtension, TypedOptionExtension;
