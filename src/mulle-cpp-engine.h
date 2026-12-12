//
//  mulle-cpp-engine.h
//  mulle-cpp-engine
//
//  Copyright (c) 2020 Nat! - Mulle kybernetiK.
//  Copyright (c) 2020 Codeon GmbH.
//  All rights reserved.
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  Redistributions of source code must retain the above copyright notice, this
//  list of conditions and the following disclaimer.
//
//  Redistributions in binary form must reproduce the above copyright notice,
//  this list of conditions and the following disclaimer in the documentation
//  and/or other materials provided with the distribution.
//
//  Neither the name of Mulle kybernetiK nor the names of its contributors
//  may be used to endorse or promote products derived from this software
//  without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
//
#ifndef mulle_cpp_engine_h__
#define mulle_cpp_engine_h__

#include <stdint.h>
#include <stddef.h>

#include <mulle-cpp-lexer/mulle-cpp-lexer.h>
#include <mulle-core/mulle-core.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Public interface of the pure-C C preprocessor engine.
 *
 * This is the Phase 1 skeleton: it owns an arena, a token payload model and a
 * source stack, and yields lexer tokens through a pull interface. Directives,
 * macro expansion, includes and the expression evaluator are layered on top in
 * later increments (see MATCHPLAN-cpp.md in the mulle-cc umbrella).
 */

#define MULLE__CPP__ENGINE_VERSION  ((0 << 20) | (0 << 8) | 3)

/* Default arena page size: one generation of tokens rarely needs more than a
 * few megabytes; a large page avoids frequent libc page allocations. */
#define MULLE_CPP_DEFAULT_ARENA_PAGESIZE  (16 * 1024 * 1024)

/* Ephemeral token arena: smaller pages so that recycling a page on rewind
 * (which zeroes the reclaimed page) stays cheap. */
#define MULLE_CPP_DEFAULT_TOKEN_ARENA_PAGESIZE  (256 * 1024)

/* status codes */
enum mulle_cpp_status
{
   mulle_cpp_ok          =  0,
   mulle_cpp_need_input  =  1,
   mulle_cpp_eof         =  2,
   mulle_cpp_error       = -1
};

/*
 * Dialects.
 *
 * mulle_cpp_dialect_init fills in the flags for one of three presets. The C
 * preset is permissive. The two GLSL ES 1.00 presets enforce the restrictions
 * of that language, so a shader that misuses the preprocessor is rejected
 * instead of being quietly preprocessed the C way. The restrictions apply
 * only to the GLSL presets: C preprocessing is unaffected.
 *
 * - no #include, #import or #include_next (allow_include = 0); a GLSL ES 1.00
 *   shader is a single translation unit
 * - #version must be the first content of the source, must carry a version
 *   number, and only 100 is accepted
 * - #if and #elif require an integer constant expression, so a floating point
 *   literal is an error where C would evaluate it
 * - redefining a macro is an error
 * - variadic macros are an error
 * - the # and ## macro operators are an error in the strict preset only
 *   (allow_hash_operators = 0); the non-strict preset tolerates them for
 *   existing shader sources
 * - an unknown directive, a malformed #define, an #elif/#else/#endif without
 *   #if, an unterminated #if and an unterminated comment are errors
 *
 * #extension, #pragma, #line, #error and #warning are accepted; #warning
 * reports severity 1, not an error. The GLSL presets predefine GL_ES=1 and
 * __VERSION__=100 when the engine is created.
 *
 * Restrictions are enforced inside the engine, not in a frontend, and every
 * error is counted even when no diagnostic callback is installed, so
 * mulle_cpp_has_error answers for an embedding caller.
 */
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
   mulle_cpp_token_directive,   /* '#' first on the logical line */
   mulle_cpp_token_eof
};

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
/* A macro name that was read while its own macro was being replaced: it must
 * not expand again, even once the replacement frame that produced it has been
 * popped and the token is rescanned from a parent frame (C11 6.10.3.4). */
#define MULLE_CPP_TOKEN_NO_EXPAND  0x02

struct mulle_cpp_extended_token
{
   struct mulle_cpp_token   base;          /* must be first */
   uint32_t                 extra_newlines;
   size_t                   nranges;       /* may be 0 or > 1 */
};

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

/* macros */
struct mulle_cpp_macro   *mulle_cpp_find_macro( struct mulle_cpp *cpp,
                                                const char *name);
/* parse and install a definition like "FOO=1" or "FOO(x,y)=x+y" (as for -D) */
int   mulle_cpp_define_macro( struct mulle_cpp *cpp, const char *definition);
int   mulle_cpp_undef_macro( struct mulle_cpp *cpp, const char *name);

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

#ifdef __cplusplus
}
#endif

#endif
