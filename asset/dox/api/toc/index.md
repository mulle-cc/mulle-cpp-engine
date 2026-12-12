# mulle-cpp-engine Library Documentation for AI
<!-- Keywords: preprocessor, C, tokens, macros, directives, arena, GLSL -->

## 1. Introduction & Purpose

`mulle-cpp-engine` is a pure-C C preprocessor engine used by `mulle-cc`,
`mulle-cpp` and the GLSL ES 1.00 shader compiler (`mulle-aex-gl`).

It solves the problem of preprocessing C/GLSL source without Objective-C,
Foundation, file I/O or an embedded parser. The host pushes source buffers and
pulls preprocessed tokens. Directives, conditionals, macro expansion, includes,
`#line` handling and diagnostics happen inside the engine. File lookup is
delegated to a host callback, so the engine stays usable in sandboxed or
non-filesystem environments.

Key properties:

- Pure C, no Objective-C or Foundation dependency.
- Arena-based token allocation with a configurable "frontspace" in front of
  every token payload, allowing a host language to place an object header
  there and expose the payload pointer as the object pointer.
- Pull interface over `mulle-cpp-lexer`.
- Dialect presets for C, GLSL ES 1.00 and GLSL ES 1.00 strict.
- Deterministic diagnostics through a callback; errors are also queryable via
  `mulle_cpp_has_error`.

Relationship to other libraries: this is the engine layer below `mulle-cpp`
and `mulle-aex-gl`. It consumes tokens from `mulle-cpp-lexer` and uses
`mulle-core` (arenas, allocators, buffer/string helpers). It does not implement
the command-line frontend or include-path search.

## 2. Key Concepts & Design Philosophy

### Pull model

The engine is not push-based. The caller:

1. creates an engine with `mulle_cpp_create`,
2. pushes one or more source buffers with `mulle_cpp_push_source` or
   `mulle_cpp_push_source_with_path`,
3. repeatedly calls `mulle_cpp_next_token` until it returns something other
   than `mulle_cpp_ok`,
4. destroys the engine with `mulle_cpp_destroy`.

A source is automatically popped when it reaches EOF. The call that exhausts
the last source returns `mulle_cpp_eof`. Any later call with an empty source
stack returns `mulle_cpp_need_input`; push another source and continue. Multiple
sources form a stack: the most recently pushed source is consumed first, then
the one below it.

### Arena allocation and token lifetime

Tokens and their range arrays are bump-allocated from an arena owned by the
engine. The byte ranges themselves normally point into caller-owned source
memory, while macro bodies and macro arguments are deep-copied into the arena
because they must outlive the source they came from.

Two arenas are used:

- A persistent arena for macros, source names, `#line` file names and other
  long-lived engine data.
- An ephemeral token arena for tokens, range arrays and expansion scratch
  data.

When `config.reclaim_tokens` is set, `mulle_cpp_next_token` recycles the token
arena whenever the engine is at top level (no active expansion frame and no
pushback). This bounds memory for streaming consumers, but tokens are then only
valid until the next call to `mulle_cpp_next_token`. Do not enable this when
building an AST that retains tokens.

### Frontspace layout

`struct mulle_cpp_token_layout` reserves `frontspace` bytes directly in front
of each token payload. The host-supplied `init` callback is invoked after
allocation with the frontspace base, the token payload and `baton`. This is how
an Objective-C bridge can stamp an object header while keeping the C token
payload and the Objective-C object at the same address. `alignment` must be a
power of two and divide `frontspace`; zero selects natural pointer alignment.

### Common and extended tokens

Most tokens are `struct mulle_cpp_token` with exactly one range and no skipped
newlines. The rare token with multiple ranges (after a line splice) or with
skipped newlines is a `struct mulle_cpp_extended_token`, which embeds the
common token as its first member and sets `MULLE_CPP_TOKEN_EXTENDED`. Always
use the accessors `mulle_cpp_token_get_nranges`,
`mulle_cpp_token_get_range` and `mulle_cpp_token_get_extra_newlines` instead of
reading the fields directly.

### Directives and dialect gating

Directives are consumed internally and produce content tokens, whitespace,
newlines and errors; the caller does not see `#define` or `#if` tokens as
normal output. Inactive conditional regions are skipped in bulk. Dialect flags
decide what is legal:

- C mode allows `#include`, `#`/`##` macro operators and `#warning`.
- GLSL ES 1.00 allows `#version` and `#extension` and `#`/`##`, but disallows
  `#include` and `#warning`.
- GLSL ES 1.00 strict additionally forbids `#`/`##`.
- GLSL dialects define `GL_ES=1` and `__VERSION__=100` at creation time.
- `__FILE__` and `__LINE__` are provided as magic tokens.

### Diagnostics and includes

All diagnostics go through `struct mulle_cpp_callbacks`. Severity `1` is a
warning and severity `2` is an error; error-severity diagnostics increment the
engine error counter. The include callback resolves a name supplied by
`#include`, `#include_next`, `#import`, `#pragma once` handling and
`__has_include` probing. The engine never opens files itself.

## 3. Core API & Data Structures

All public declarations below are copied verbatim from
`src/mulle-cpp-engine.h`. That header is the only public header of this
library.

### 3.1. `mulle-cpp-engine.h`

#### Version and arena defaults

```c
#define MULLE__CPP__ENGINE_VERSION  ((0 << 20) | (0 << 8) | 3)

/* Default arena page size: one generation of tokens rarely needs more than a
 * few megabytes; a large page avoids frequent libc page allocations. */
#define MULLE_CPP_DEFAULT_ARENA_PAGESIZE  (16 * 1024 * 1024)

/* Ephemeral token arena: smaller pages so that recycling a page on rewind
 * (which zeroes the reclaimed page) stays cheap. */
#define MULLE_CPP_DEFAULT_TOKEN_ARENA_PAGESIZE  (256 * 1024)
```

`MULLE__CPP__ENGINE_VERSION` encodes major, minor and patch in a 32-bit value.
The two page-size macros are the defaults used when the corresponding
`mulle_cpp_config` field is zero.

#### Status codes

```c
enum mulle_cpp_status
{
   mulle_cpp_ok          =  0,
   mulle_cpp_need_input  =  1,
   mulle_cpp_eof         =  2,
   mulle_cpp_error       = -1
};
```

- `mulle_cpp_ok`: a token was produced.
- `mulle_cpp_need_input`: no source is on the stack; push one and continue.
- `mulle_cpp_eof`: all sources are exhausted.
- `mulle_cpp_error`: a hard engine/API error occurred.

`mulle_cpp_next_token` can return all four. The source stack functions
(`mulle_cpp_push_source`, `mulle_cpp_push_source_with_path`,
`mulle_cpp_pop_source`) return only `mulle_cpp_ok` or `mulle_cpp_error`.

#### Dialects

```c
enum mulle_cpp_dialect_kind
{
   mulle_cpp_dialect_c                = 0,
   mulle_cpp_dialect_glsl_es_100      = 1,
   mulle_cpp_dialect_glsl_es_100_strict = 2
};

struct mulle_cpp_dialect
{
   enum mulle_cpp_dialect_kind   kind;
   int   allow_include;
   int   allow_hash_operators;
   int   allow_trigraphs;
   int   allow_version;
   int   allow_extension;
   int   allow_warning;
};
```

`kind` selects the dialect family. The boolean fields enable or disable
individual constructs. Use `mulle_cpp_dialect_init` to get the preset flags;
do not hand-assemble them unless you intentionally want a custom dialect.

Important subtlety: `mulle_cpp_create` applies the preset defaults only when
all six dialect flags are zero. If you set even one flag yourself, the other
flags are used exactly as passed. The safest pattern is `memset` the config and
then call `mulle_cpp_dialect_init`, or set only `config.dialect.kind` on a
zeroed config.

#### Token kinds

```c
enum mulle_cpp_token_kind
{
   mulle_cpp_token_unknown = 0,
   mulle_cpp_token_whitespace,
   mulle_cpp_token_newline,
   mulle_cpp_token_identifier,
   mulle_cpp_token_number,
   mulle_cpp_token_string,
   mulle_cpp_token_characters,
   mulle_cpp_token_operator,
   mulle_cpp_token_directive,   /* '#' at start of line */
   mulle_cpp_token_eof
};
```

`mulle_cpp_token_eof` exists as a kind but the normal end-of-input signal is
the `mulle_cpp_eof` status. The engine emits whitespace and newline tokens so a
consumer can reconstruct formatting. `mulle_cpp_token_directive` describes a
`#` token when directives are exposed lexically; normal preprocessing consumes
directives internally.

#### Macro structure

```c
struct mulle_cpp;
struct mulle_cpp_token;

/*
 * A macro definition.
 *
 * `body` tokens live in the engine arena. Their byte ranges point into
 * arena-owned copies, so a macro survives the source it was defined in.
 */
struct mulle_cpp_macro
{
   struct mulle_cpp_macro   *next;
   char                     *name;
   unsigned int             hash;             /* cached name hash */
   int                      is_function;
   int                      is_variadic;
   size_t                   nparams;
   char                     **params;
   char                     *variadic_name;   /* defaults to __VA_ARGS__ */
   size_t                   nbody;
   struct mulle_cpp_token   **body;
   int                      expanding;        /* recursion guard */
};
```

Queried with `mulle_cpp_find_macro`. Treat the fields as read-only. `params`
holds `nparams` parameter names; `body` holds `nbody` tokens. `is_function`
distinguishes `FOO(x)` from `FOO`. `is_variadic` indicates a trailing `...`
parameter, whose name is `variadic_name` (usually `__VA_ARGS__`).
`expanding` is an internal recursion guard; do not modify it.

#### Callbacks

```c
/* What the include callback is answering: a plain `#include`, an Objective-C
 * `#import`, or GCC's `#include_next`. */
enum mulle_cpp_include_kind
{
   mulle_cpp_include_normal = 0,
   mulle_cpp_include_import,
   mulle_cpp_include_next
};

struct mulle_cpp_callbacks
{
   void  (*diagnostic)( void *baton, const char *file, size_t line,
                        size_t column, int severity, const char *message);
   /* `including_path` is the resolved path of the file containing the
    * directive (NULL for a source pushed without one), so the callback can
    * resolve a quoted include relative to it. `resolved_path` may be set to
    * the full path the name resolved to; the engine keeps it with the source
    * and passes it on as `including_path` for nested includes.
    *
    * `is_next` is set for #include_next, which must continue the search after
    * the including file's directory. `depth` is the nesting level the included
    * file will have (the root source is 1), for gcc -H style tracing; it is 0
    * for a __has_include probe, which pushes no source. Which directive asked
    * is not a parameter: ask `mulle_cpp_current_include_kind()` instead. */
   int   (*include)( void *baton, const char *name, int system,
                     int is_next, int depth,
                     const char *including_path,
                     const void **bytes, size_t *length,
                     const char **resolved_name,
                     const char **resolved_path);
   /* Called for every `#pragma` in active text, before the engine drops the
    * directive. `tokens` are the tokens following `#pragma`, whitespace
    * included and macros not expanded; `tokens[ 0]` is the pragma name. They
    * are only valid for the duration of the call. The engine interprets
    * `#pragma once` itself; every other pragma is lost unless the host keeps
    * it here (mulle-cc takes `#pragma pack` this way). */
   void  (*pragma)( void *baton, struct mulle_cpp_token **tokens, size_t n);
   void *baton;
};
```

`diagnostic` receives `file`, `line`, `column`, an integer `severity`
(1 = warning, 2 = error) and a message. `file` may be `NULL`. Installing no
callback is legal; error severity is still counted for
`mulle_cpp_has_error`.

`include` must return nonzero when it resolved the request. On success it must
set `*bytes` and `*length` to the included source and should set
`*resolved_name` to the name used for the included source. It may set
`*resolved_path` to a full path, which the engine records and passes as
`including_path` to nested includes. Return zero when the include cannot be
resolved; the engine then emits an error diagnostic rather than silently
dropping it. `system` is nonzero for `#include <...>`, zero for `#include
"..."`. `is_next` is set for `#include_next`. `depth` is the nesting level of
the file about to be included (root source is 1), or 0 for a `__has_include`
probe. To learn which directive is being answered, call
`mulle_cpp_current_include_kind` (see below).

`pragma` is called for every `#pragma` in active text, just before the engine
drops the directive. `tokens` holds `n` tokens following `#pragma`, whitespace
included and macros not expanded; `tokens[ 0]` is the pragma name. The token
pointers are only valid for the duration of the call. The engine handles
`#pragma once` itself; every other pragma is discarded unless the host keeps it
here.

#### Token layout

```c
/*
 * Token layout configuration.
 *
 * Tokens are allocated from a `struct mulle_arena`. `frontspace` bytes are
 * reserved directly in front of the token payload, so that a host language
 * (e.g. Objective-C) can place its object header there and hand out the
 * payload pointer as the object pointer.
 *
 * `init`, if set, is called after allocation with the frontspace base, the
 * token payload and `baton`. It lets the host initialize its metadata.
 *
 * `alignment` must be a power of two and must also divide `frontspace`
 * (frontspace is rounded up to the next multiple internally). Pass 0 to use
 * the natural pointer alignment.
 */
struct mulle_cpp_token_layout
{
   size_t   frontspace;
   size_t   alignment;
   void     (*init)( void *frontspace, struct mulle_cpp_token *token,
                     void *baton);
   void     *baton;
};
```

A zeroed layout is the normal C-only configuration: no frontspace, no init
callback, natural pointer alignment.

#### Engine configuration

```c
struct mulle_cpp_config
{
   struct mulle_cpp_dialect       dialect;
   struct mulle_cpp_callbacks     callbacks;
   struct mulle_cpp_token_layout  token_layout;
   size_t                         arena_pagesize;
   /* Ephemeral token memory is taken from a separate arena. When
    * `reclaim_tokens` is set, that arena is reset whenever the engine is at
    * the top level (no expansion frame, no pushback) between calls, so a
    * streaming consumer that does not retain tokens uses bounded memory.
    * Tokens are then only valid until the next call to
    * mulle_cpp_next_token. Leave unset when building an AST. */
   size_t                         token_arena_pagesize;
   int                            reclaim_tokens;
   /* Backing allocator for arenas and bookkeeping. NULL selects the default
    * allocator. Allocation failure is routed through its `fail` handler and
    * never returns NULL, so engine functions do not check for allocation
    * failure. */
   struct mulle_allocator         *allocator;
};
```

Always zero-initialize a config before filling fields. `arena_pagesize` and
`token_arena_pagesize` of zero select the `MULLE_CPP_DEFAULT_*` values.
`allocator` of `NULL` selects the default allocator. Allocation failure is
terminal and routed through the allocator's fail handler; successful engine
functions do not return `NULL` because of memory exhaustion.

#### Token payload

```c
/*
 * The token payload. Ranges point into source memory owned by the caller and
 * outlive the token. Tokens themselves are allocated from the engine arena and
 * are only valid until the arena is reset.
 *
 * This is the common token: exactly one range, no skipped newlines. The rare
 * token that needs more (multiple ranges after a line splice, or non-zero
 * extra_newlines) is a `struct mulle_cpp_extended_token`, which embeds this
 * as its first member and is flagged with MULLE_CPP_TOKEN_EXTENDED. Use the
 * accessors below rather than reading `ranges`/`nranges` directly.
 */
struct mulle_cpp_token
{
   mulle_cpp_lexer_code_t              code;      /* raw lexer code */
   uint8_t                   kind;      /* enum mulle_cpp_token_kind */
   uint8_t                   flags;     /* MULLE_CPP_TOKEN_* */
   uint32_t                  line;
   const char                *file;     /* source name (or #line file) */
   struct mulle_cpp_lexer_range        *ranges;   /* copied into the arena (>= 1 range) */
};

#define MULLE_CPP_TOKEN_EXTENDED   0x01

struct mulle_cpp_extended_token
{
   struct mulle_cpp_token   base;          /* must be first */
   uint32_t                 extra_newlines;
   size_t                   nranges;       /* may be 0 or > 1 */
};
```

`code` is the raw lexer code from `mulle-cpp-lexer`; `kind` is the portable
engine classification. `line` is one-based (adjusted by `#line`). `file` is the
source name or the `#line` file override. Token text is accessed through the
ranges. Never free a token; the arena owns it.

#### Inline token accessors

```c
static inline int
   mulle_cpp_token_is_extended( struct mulle_cpp_token *token)
{
   return( token && (token->flags & MULLE_CPP_TOKEN_EXTENDED));
}

/* Number of ranges. The common token always has exactly one. */
static inline size_t
   mulle_cpp_token_get_nranges( struct mulle_cpp_token *token)
{
   if( ! token)
      return( 0);
   if( token->flags & MULLE_CPP_TOKEN_EXTENDED)
      return( ((struct mulle_cpp_extended_token *) token)->nranges);
   return( token->ranges ? 1 : 0);
}

/* The i-th range (0 <= i < mulle_cpp_token_get_nranges( token)). */
static inline struct mulle_cpp_lexer_range *
   mulle_cpp_token_get_range( struct mulle_cpp_token *token, size_t i)
{
   return( &token->ranges[ i]);
}

/* Skipped newlines (only meaningful for whitespace/comment tokens). */
static inline uint32_t
   mulle_cpp_token_get_extra_newlines( struct mulle_cpp_token *token)
{
   if( ! token || ! (token->flags & MULLE_CPP_TOKEN_EXTENDED))
      return( 0);
   return( ((struct mulle_cpp_extended_token *) token)->extra_newlines);
}
```

`mulle_cpp_token_is_extended`, `mulle_cpp_token_get_nranges` and
`mulle_cpp_token_get_extra_newlines` are NULL-safe.
`mulle_cpp_token_get_range` is not: it dereferences `token` and assumes
`0 <= i < mulle_cpp_token_get_nranges( token)`. Use these accessors rather
than casting or reading `ranges`/`nranges` directly.

#### Engine lifecycle

```c
/* engine lifecycle */
struct mulle_cpp   *mulle_cpp_create( struct mulle_cpp_config config);
void                mulle_cpp_destroy( struct mulle_cpp *cpp);

/* 1 if the engine emitted a diagnostic of error severity, 0 otherwise. This
 * is the same verdict the mulle-cpp command line turns into its exit status,
 * so an embedding caller need not watch the diagnostic callback to know
 * whether preprocessing succeeded. */
int                 mulle_cpp_has_error( struct mulle_cpp *cpp);

/* fill a dialect with the default flags for the given kind */
void                mulle_cpp_dialect_init( struct mulle_cpp_dialect *dialect,
                                            enum mulle_cpp_dialect_kind kind);
```

- `mulle_cpp_create`: allocates and initializes the engine. It never returns
  `NULL` on allocation failure; the allocator's fail handler is invoked
  instead. In GLSL dialects it installs `GL_ES=1` and `__VERSION__=100`.
- `mulle_cpp_destroy`: tears down all sources, macros and arenas. Safe on
  `NULL`. Destroying an engine with a populated source stack is safe and does
  not leak.
- `mulle_cpp_has_error`: returns the number of error-severity diagnostics
  (nonzero means failure) or 0. Safe on `NULL`.
- `mulle_cpp_dialect_init`: fills a dialect struct with the preset flags for
  `kind`; safe on a `NULL` dialect pointer (does nothing).

#### Arena and source-name helpers

```c
/* the arena backing tokens and other engine allocations */
struct mulle_arena *mulle_cpp_get_arena( struct mulle_cpp *cpp);

/* the current source's file name (line_file if set, else name) */
const char         *mulle_cpp_get_source_name( struct mulle_cpp *cpp);

/* What the include callback is answering right now; `mulle_cpp_include_normal`
 * outside one, and in a `__has_include` probe. A host that keeps `#import`
 * apart from `#include` (mulle-cc transcribes the first and keeps the second)
 * reads it there instead of rescanning the directive lines. */
enum mulle_cpp_include_kind
                   mulle_cpp_current_include_kind( struct mulle_cpp *cpp);

/* general purpose arena allocation (no frontspace, no callback) */
void               *mulle_cpp_alloc( struct mulle_cpp *cpp,
                                     size_t size,
                                     unsigned int alignment);
```

- `mulle_cpp_get_arena`: returns `NULL` for a `NULL` engine.
- `mulle_cpp_get_source_name`: returns `NULL` when the engine or source is
  `NULL`; otherwise the current source name, honoring `#line`.
- `mulle_cpp_current_include_kind`: returns the `enum mulle_cpp_include_kind`
  describing the include callback currently in flight (`#include`, `#import` or
  `#include_next`). It is `mulle_cpp_include_normal` outside an include
  callback and during a `__has_include` probe. It lets a host that treats
  `#import` differently from `#include` distinguish them without rescanning the
  directive text.
- `mulle_cpp_alloc`: bump-allocates from the persistent arena. `size == 0` or
  a `NULL` engine is a terminal programmer error; `alignment == 0` selects
  pointer alignment. Never returns `NULL` for a valid request.

#### Source stack

```c
/* source stack */
int   mulle_cpp_push_source( struct mulle_cpp *cpp,
                             const char *name,
                             const void *bytes,
                             size_t length);
/* same, but records the resolved path. Nested quoted includes are resolved
 * against its directory by the include callback. */
int   mulle_cpp_push_source_with_path( struct mulle_cpp *cpp,
                                       const char *name,
                                       const char *path,
                                       const void *bytes,
                                       size_t length);
int   mulle_cpp_pop_source( struct mulle_cpp *cpp);
```

- `mulle_cpp_push_source`: pushes a source buffer. `name` is copied into the
  arena; `bytes` is not copied and must stay valid until preprocessing of that
  source is finished. Returns `mulle_cpp_ok` on success or
  `mulle_cpp_error` for a `NULL` engine or `NULL` bytes.
- `mulle_cpp_push_source_with_path`: same, but also records the resolved
  filesystem path. Nested quoted includes are resolved relative to its
  directory by the include callback, and the path is passed as
  `including_path`.
- `mulle_cpp_pop_source`: pops the current source early. Returns
  `mulle_cpp_error` if the engine is `NULL` or the stack is empty. Sources are
  also popped automatically at EOF. Popping a source with an unterminated
  `#if` group reports an error in GLSL dialects.

#### Pull model

```c
/* pull model */
MULLE_C_NONNULL_FIRST_SECOND
int   _mulle_cpp_next_token( struct mulle_cpp *cpp,
                             struct mulle_cpp_token **token);

static inline int
   mulle_cpp_next_token( struct mulle_cpp *cpp,
                         struct mulle_cpp_token **token)
{
   if( ! cpp || ! token)
      return( mulle_cpp_error);
   return( _mulle_cpp_next_token( cpp, token));
}
```

Call `mulle_cpp_next_token` repeatedly. It returns `mulle_cpp_ok` and stores
the next token in `*token`, or a status as described in section 3.1. The inline
wrapper is the NULL-safe public entry point.

#### Macros

```c
/* macros */
struct mulle_cpp_macro   *mulle_cpp_find_macro( struct mulle_cpp *cpp,
                                                const char *name);
/* parse and install a definition like "FOO=1" or "FOO(x,y)=x+y" (as for -D) */
int   mulle_cpp_define_macro( struct mulle_cpp *cpp, const char *definition);
int   mulle_cpp_undef_macro( struct mulle_cpp *cpp, const char *name);
```

- `mulle_cpp_find_macro`: returns the live macro definition or `NULL` if it is
  not defined. The returned pointer is engine-owned; do not free it.
- `mulle_cpp_define_macro`: installs a definition from command-line `-D`
  syntax: `FOO`, `FOO=bar`, `FOO(x,y)=x+y`. A later definition of the same
  name replaces the earlier one (C) and is an error in GLSL dialects. Returns
  `mulle_cpp_error` for a `NULL` engine or definition.
- `mulle_cpp_undef_macro`: removes a macro. Removing an absent macro succeeds.
  Returns `mulle_cpp_ok` even for a `NULL` engine or name.

#### Token text helpers

```c
/* token helpers */

static inline int   mulle_cpp_token_is_space( struct mulle_cpp_token *token)
{
   return( token && token->kind == mulle_cpp_token_whitespace);
}

static inline int   mulle_cpp_token_is_newline( struct mulle_cpp_token *token)
{
   return( token && token->kind == mulle_cpp_token_newline);
}

static inline int   mulle_cpp_token_is_identifier( struct mulle_cpp_token *token)
{
   return( token && token->kind == mulle_cpp_token_identifier);
}

size_t mulle_cpp_token_get_length( struct mulle_cpp_token *token);
size_t mulle_cpp_token_get_bytes( struct mulle_cpp_token *token,
                                  char *dst, size_t max);
```

- `mulle_cpp_token_is_space`, `_is_newline`, `_is_identifier`: NULL-safe kind
  predicates.
- `mulle_cpp_token_get_length`: total text length across all ranges; 0 for a
  `NULL` token.
- `mulle_cpp_token_get_bytes`: copies at most `max` bytes of token text into
  `dst` and returns the number copied. It does not NUL-terminate. Returns 0 if
  `token`, `dst` or `max` is zero/NULL. Use `mulle_cpp_token_get_length` plus
  one byte if you need a NUL-terminated copy.

## 4. Performance Characteristics

- Token allocation is an arena bump: O(1) per token. There is no per-token
  `malloc`/`free`.
- Macro lookup uses a hash table keyed by the cached macro name hash. Average
  lookup is O(1); the table grows when the load factor exceeds 4. Finding a
  macro when none are defined is a constant-time early return.
- Macro expansion uses an explicit expansion-frame stack rather than recursion.
  Nested expansion and argument prescan are supported.
- Common tokens (one range, no skipped newlines) use a compact single arena
  allocation with the range slot trailing the payload. Extended tokens cost one
  extra allocation-size branch.
- Caller source bytes are referenced, not copied; macro bodies and arguments
  are copied into the arena. The total cost is therefore close to lexing plus
  the size of expanded macro text.
- With `reclaim_tokens`, memory use for streaming is bounded by the token arena
  page size (default 256 KiB); without it, all tokens emitted since creation
  remain valid.
- `mulle_cpp_destroy` frees the engine in one pass; there is no per-token
  teardown.
- Include resolution cost is entirely in the host callback; the engine adds
  only directive parsing and source-stack management.
- Thread safety: an engine instance is not thread-safe and must not be shared
  between threads without external locking. Separate engines are independent.
  Diagnostic and include callbacks execute synchronously on the calling thread.

## 5. AI Usage Recommendations & Patterns

### Best practices

- Always `memset(&config, 0, sizeof(config))` before filling it. A zeroed
  config is valid C mode with default dialect flags.
- Prefer `mulle_cpp_dialect_init(&config.dialect, kind)` for GLSL or for
  explicitly named presets, then override individual flags if needed.
- Keep source bytes alive for as long as the source can still be read. Source
  names are copied, but source buffers are not.
- Drain with `while( (rval = mulle_cpp_next_token( cpp, &token)) ==
  mulle_cpp_ok)` and then branch on `rval`: `mulle_cpp_eof` is normal
  completion, `mulle_cpp_need_input` means push another source,
  `mulle_cpp_error` is a hard failure.
- Set `config.callbacks.diagnostic` to observe warnings/errors. Even without a
  callback, check `mulle_cpp_has_error(cpp)` for the final verdict.
- Use `config.callbacks.include` and set `config.dialect.allow_include = 1`
  (or use the C preset) when preprocessing includes. Return zero for
  unresolvable names; do not fabricate empty content silently.
- Use `config.reclaim_tokens = 1` only for streaming consumers that process a
  token before requesting the next one.
- Use `mulle_cpp_define_macro` for command-line-style definitions rather than
  synthesizing `#define` source text.

### Common pitfalls

- Do not read or write internal `_`-prefixed engine symbols. In particular,
  prefer the inline `mulle_cpp_next_token` wrapper over calling
  `_mulle_cpp_next_token` directly.
- Do not retain token pointers when `reclaim_tokens` is enabled; they are
  overwritten/recycled on the next pull.
- Do not free tokens, macro definitions or source names; they are arena-owned.
- Do not assume `mulle_cpp_has_error` is only 0 or 1; it returns the error
  count. Test it as a boolean.
- Do not set only some dialect flags and expect the rest of the preset. Preset
  defaults are applied only when all six flags are zero.
- Do not use `token->ranges[0]` for text without checking whether the token is
  extended. Use `mulle_cpp_token_get_bytes` or the range accessors.
- `mulle_cpp_token_get_bytes` truncates and does not NUL-terminate. Allocate
  one extra byte and terminate manually.
- Pushing a source with `mulle_cpp_push_source` after EOF is supported and is
  how a streaming caller feeds additional chunks/files.
- A source ending in an unterminated `#if` is malformed; in GLSL dialects this
  becomes an error when the source is popped or destroyed.
- The engine performs no filesystem I/O and no include-path search. Without an
  include callback, includes cannot resolve.

### Idiomatic usage

The idiomatic mulle-sde/C pattern is: zero the config on the stack, select a
dialect, optionally install callbacks and a token layout, create the engine,
push sources, pull until EOF, check `mulle_cpp_has_error`, then destroy.

## 6. Integration Examples

### Example 1: Creating an engine and streaming preprocessed tokens

```c
#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <stdio.h>
#include <string.h>


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_token     *token;
   const char                 *source;
   char                       buf[ 64];
   size_t                     n;
   int                        rval;

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_c;

   cpp    = mulle_cpp_create( config);
   source = "#define N 2\n"
            "int x = N;\n";

   mulle_cpp_push_source( cpp, "demo.c", source, strlen( source));

   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      if( token->kind == mulle_cpp_token_newline)
      {
         printf( "newline\n");
         continue;
      }

      n       = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n] = 0;
      printf( "%u [%s]\n", (unsigned int) token->kind, buf);
   }

   if( rval != mulle_cpp_eof)
      fprintf( stderr, "preprocessing stopped with status %d\n", rval);
   if( mulle_cpp_has_error( cpp))
      fprintf( stderr, "preprocessing reported errors\n");

   mulle_cpp_destroy( cpp);
   return( rval == mulle_cpp_eof ? 0 : 1);
}
```

`N` is expanded to `2`; the `#define` directive itself produces no output
token. Whitespace and newline tokens remain visible so formatting can be
reconstructed.

### Example 2: Reserving frontspace for host metadata

```c
#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <stdint.h>
#include <stdio.h>
#include <string.h>

#define FRONTSPACE  32
#define ALIGNMENT   16
#define MAGIC       0xCAFEBABEUL


static void   init_metadata( void *frontspace,
                             struct mulle_cpp_token *token,
                             void *baton)
{
   unsigned long   *magic;
   void            **last;

   magic    = (unsigned long *) frontspace;
   magic[ 0] = MAGIC;

   last  = (void **) baton;
   *last = frontspace;

   (void) token;
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_token     *token;
   const char                 *source;
   void                       *last;
   int                        rval;

   last = NULL;
   memset( &config, 0, sizeof( config));
   config.dialect.kind              = mulle_cpp_dialect_c;
   config.token_layout.frontspace   = FRONTSPACE;
   config.token_layout.alignment    = ALIGNMENT;
   config.token_layout.init         = init_metadata;
   config.token_layout.baton        = &last;

   cpp    = mulle_cpp_create( config);
   source = "foo 42\n";
   mulle_cpp_push_source( cpp, "frontspace", source, strlen( source));

   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      if( (char *) token - (char *) last != FRONTSPACE)
      {
         fprintf( stderr, "frontspace mismatch\n");
         break;
      }
      printf( "aligned=%d\n",
              ((uintptr_t) token % ALIGNMENT) == 0);
   }

   mulle_cpp_destroy( cpp);
   return( 0);
}
```

`last` is updated by the layout callback for each newly allocated token, and
the token payload is exactly `FRONTSPACE` bytes after the metadata area.

### Example 3: Resolving includes and defining macros from the host

```c
#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <stdio.h>
#include <string.h>


static int   include_cb( void *baton, const char *name, int system,
                         int is_next, int depth,
                         const char *including_path,
                         const void **bytes, size_t *length,
                         const char **resolved_name,
                         const char **resolved_path)
{
   (void) baton;
   (void) system;
   (void) is_next;
   (void) depth;
   (void) including_path;

   if( ! strcmp( name, "config.h"))
   {
      *bytes         = "#define FEATURE 1\n";
      *length        = strlen( "#define FEATURE 1\n");
      *resolved_name = "config.h";
      *resolved_path = "/virtual/config.h";
      return( 1);
   }
   return( 0);
}


static void   diagnostic_cb( void *baton, const char *file, size_t line,
                             size_t column, int severity,
                             const char *message)
{
   (void) baton;
   (void) column;

   fprintf( stderr, "%s:%zu: severity %d: %s\n",
            file ? file : "(source)", line, severity, message);
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_macro     *macro;
   struct mulle_cpp_token     *token;
   const char                 *source;
   char                       buf[ 64];
   size_t                     n;
   int                        rval;

   memset( &config, 0, sizeof( config));
   mulle_cpp_dialect_init( &config.dialect, mulle_cpp_dialect_c);
   config.callbacks.include    = include_cb;
   config.callbacks.diagnostic = diagnostic_cb;

   cpp = mulle_cpp_create( config);

   mulle_cpp_define_macro( cpp, "VERSION=3");

   macro = mulle_cpp_find_macro( cpp, "VERSION");
   if( macro)
      printf( "VERSION body has %zu tokens\n", macro->nbody);

   source = "#include \"config.h\"\n"
            "#if FEATURE\n"
            "enabled\n"
            "#endif\n";
   mulle_cpp_push_source( cpp, "main.c", source, strlen( source));

   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      if( token->kind == mulle_cpp_token_newline)
         continue;

      n       = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n] = 0;
      if( token->kind != mulle_cpp_token_whitespace)
         printf( "[%s]", buf);
   }
   printf( "\n" );

   mulle_cpp_undef_macro( cpp, "VERSION");

   if( mulle_cpp_has_error( cpp))
      fprintf( stderr, "errors were reported\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
```

The include callback returns bytes owned by the program (here string
literals), so no lifetime management is needed. Real embedders may point into
mapped files or heap buffers, provided they stay alive until the source is
finished.

## 7. Dependencies

Direct `mulle-sde` dependency (from `.mulle/etc/sourcetree/config`):

- `mulle-cpp-lexer` — the lexer that produces raw codes and ranges consumed by
  this engine.

The public header also includes `mulle-core/mulle-core.h` for
`struct mulle_arena`, `struct mulle_allocator`, `mulle_cpp_lexer_code_t` and
related helpers. `mulle-core` is supplied through the lexer dependency chain;
it is not declared as a separate direct dependency in this project's
sourcetree config.