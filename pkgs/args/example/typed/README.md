# Examples of using `package:args/typed.dart`

Run `dart pub get` in this directory first.

## `greet.dart`: every `Arg` factory kind on a plain `ArgParser`

```sh
dart run greet.dart --help
dart run greet.dart -n Jake
dart run greet.dart -n Jake --lang=french -s boxed -t 2 --tag=a,b --indent=4
dart run greet.dart -n Jake --times=lots      # int validated at parse time
dart run greet.dart -n Jake --lang=fr         # only mapped enum names allowed
dart run greet.dart                           # missing mandatory option
```

## `build_tool.dart`: bundles with `CommandRunner`

```sh
dart run build_tool.dart help build
dart run build_tool.dart -v help build        # also shows verboseOnly options
dart run build_tool.dart build -m debug -j 8 -DFOO=1 -DBAR=2
dart run build_tool.dart build --no-tree-shake-icons --timeout=abc
dart run build_tool.dart build -DFOO          # convertEach rejects it
dart run build_tool.dart help run             # diamond: one "Target options:"
dart run build_tool.dart -v run -d pixel
dart run build_tool.dart -v clean             # valueOrDefault on unregistered
dart run build_tool.dart oops                 # identity / conflict errors
```
