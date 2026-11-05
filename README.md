# mulle-cpp-engine

A pure-C C preprocessor engine for `mulle-cc`, `mulle-cpp` and the GLSL ES
1.00 shader compiler (`mulle-aex-gl`).

This repository started as a clone of `MulleCPreprocessor` (the Objective-C
implementation) and is being rewritten in place into a C engine:

- `src/` — the C engine (arena, token payload, pull interface over
  `mulle-cpp-lexer`).
- `src-objc-reference/` — the original Objective-C implementation, kept as the
  porting reference.
- `test-objc-reference/` — the original Objective-C golden test suite, kept as
  the behavioral baseline.
- `test/` — the C engine test suite.

The Objective-C sources and tests are **not built**. They remain only until the
C port reaches behavioral parity (see `MATCHPLAN-cpp.md` in the `mulle-cc`
umbrella repository).

## Status

Phase 1, increment 1: engine skeleton. The engine owns a `struct mulle_arena`
(from `mulle-storage`) and yields lexer tokens through a pull interface. Tokens
are bump-allocated from the arena with a configurable `frontspace` in front of
the payload, so a host language can place an object header there and expose the
payload pointer as the object pointer. An `init` callback lets the host fill in
that metadata. Directives, macro expansion, includes and the expression
evaluator follow in later increments.

## Build

```
mulle-sde craft
```

## Test

```
mulle-sde test craft
mulle-sde test run
```
