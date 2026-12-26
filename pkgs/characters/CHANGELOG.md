## 1.4.2-wip

* Clarify that `Characters` equality does not normalize Unicode strings.
* Fix a `RangeError` when iterating backwards over a string or substring
  starting with an unpaired trailing surrogate.
* Fix searches such as `contains`, `findFirst` and `replaceAll` after an
  earlier occurrence of the pattern was rejected for not being on a grapheme
  cluster boundary. A match at the very end of the searched range was missed,
  and a match inside a grapheme cluster could be accepted.

## 1.4.1

* Run `dart format` with the new style.
* Performance improvement for non-BMP characters.

## 1.4.0

* Updated to use Unicode 16.0.0.

## 1.3.1

* Fixed README rendering on pub.dev and API docs.
* Require Dart `^3.4.0`.
* Move to `dart-lang/core` monorepo.

## 1.3.0

* Updated to use Unicode 15.0.0.

## 1.2.1

* Update the value of the pubspec `repository` field.

## 1.2.0

* Fix `Characters.where` which unnecessarily did the iteration and test twice.
* Adds `Characters.empty` constant and makes `Characters("")` return it.
* Changes the argument type of `Characters.contains` to (covariant) `String`.
  The implementation still accepts `Object?`, so it can be cast to
  `Iterable<Object?>`, but you get warned if you try to call directly with a
  non-`String`.

## 1.1.0

* Stable release for null safety.
* Added `stringBeforeLength` and `stringAfterLength` to `CharacterRange`.
* Added `CharacterRange.at` constructor.
* Added `getRange(start, end)` and `characterAt(pos)` to `Characters`
  as alternative to `.take(end).skip(start)` and `getRange(pos, pos + 1)`.
* Change some positional parameter names from `other` to `characters`.

## 1.0.0

* Core APIs deemed stable; package version set to 1.0.0.
* Added `split` methods on `Characters` and `CharacterRange`.

## 0.5.0

* Change [codeUnits] getter to [utf16CodeUnits] which returns an iterable.
  This avoids leaking that the underlying string has efficient UTF-16
  code unit access in the API, and allows the same interface to be
  just as efficiently implemented on top of UTF-8.

## 0.4.0

* Added an extension method on `String` to allow easy access to the `Characters`
  of the string:

  ```dart
  print('The first character is: ' + myString.characters.first)
  ```

* Updated Dart SDK dependency to Dart 2.6.0

## 0.3.1

* Added small example in `example/main.dart`
* Enabled pedantic lints and updated code to resolve issues.

## 0.3.0

* Updated API which does not expose the underlying string indices.

## 0.1.0

* Initial release
