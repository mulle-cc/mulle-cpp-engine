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

## Dialects

`mulle_cpp_dialect_init( &config.dialect, kind)` selects one of three presets:

| kind | behaviour |
| --- | --- |
| `mulle_cpp_dialect_c` | permissive C preprocessing, includes and `#`/`##` |
| `mulle_cpp_dialect_glsl_es_100` | GLSL ES 1.00, tolerating `#`/`##` |
| `mulle_cpp_dialect_glsl_es_100_strict` | GLSL ES 1.00 as specified, no `#`/`##` |

The GLSL ES 1.00 presets reject what the specification does not allow, instead
of preprocessing it the way C would:

- `#include`, `#import` and `#include_next` are errors: a shader is a single
  translation unit.
- `#version` must be the first content of the source, must carry a version
  number, and only `100` is accepted.
- `#if` and `#elif` require an integer constant expression, so a floating
  point literal is an error where C would evaluate it.
- Redefining a macro is an error.
- Variadic macros are an error.
- The `#` and `##` macro operators are an error in the strict preset only; the
  non-strict preset keeps them for existing shader sources.
- An unknown directive, a malformed `#define`, an `#elif`/`#else`/`#endif`
  without `#if`, an unterminated `#if` and an unterminated comment are errors.

`#extension`, `#pragma`, `#line`, `#error` and `#warning` are accepted, with
`#warning` at severity 1 (not an error). The GLSL presets predefine `GL_ES=1`
and `__VERSION__=100` when the engine is created.

These rules live in the engine, not in a frontend, and every error is counted
even when no diagnostic callback is installed: `mulle_cpp_has_error( cpp)` tells
an embedder whether preprocessing succeeded, and it is the same verdict the
`mulle-cpp` command line turns into its exit status.

## Build

```
mulle-sde craft
```

## Test

```
mulle-sde test craft
mulle-sde test run
```
