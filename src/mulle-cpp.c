//
//  mulle-cpp.c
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
#include "mulle-cpp-engine.h"

#include <assert.h>
#include <stdlib.h>
#include <string.h>


/*
 * The directives the engine knows about. Order is irrelevant, lookup is by
 * name. `include_next` is a GCC extension, `import` an Objective-C one; both
 * are gated by dialect flags.
 */
enum mulle_cpp_directive
{
   mulle_cpp_directive_none = 0,
   mulle_cpp_directive_define,
   mulle_cpp_directive_undef,
   mulle_cpp_directive_if,
   mulle_cpp_directive_ifdef,
   mulle_cpp_directive_ifndef,
   mulle_cpp_directive_elif,
   mulle_cpp_directive_else,
   mulle_cpp_directive_endif,
   mulle_cpp_directive_include,
   mulle_cpp_directive_include_next,
   mulle_cpp_directive_import,
   mulle_cpp_directive_line,
   mulle_cpp_directive_error,
   mulle_cpp_directive_warning,
   mulle_cpp_directive_pragma,
   mulle_cpp_directive_ident,
   mulle_cpp_directive_version,
   mulle_cpp_directive_extension,
   mulle_cpp_directive_unknown
};

/*
 * Dispatch on the name length first: one compare rejects nearly every
 * identifier, where a linear strcmp chain walked up to 18 entries for the
 * common names. `name` need not be NUL terminated, `len` bounds it.
 */
static enum mulle_cpp_directive
   _mulle_cpp_directive_lookup( const char *name, size_t len)
{
   switch( len)
   {
   case 2 :
      if( ! memcmp( name, "if", 2))
         return( mulle_cpp_directive_if);
      break;

   case 4 :
      if( ! memcmp( name, "elif", 4))
         return( mulle_cpp_directive_elif);
      if( ! memcmp( name, "else", 4))
         return( mulle_cpp_directive_else);
      if( ! memcmp( name, "line", 4))
         return( mulle_cpp_directive_line);
      break;

   case 5 :
      if( ! memcmp( name, "undef", 5))
         return( mulle_cpp_directive_undef);
      if( ! memcmp( name, "ifdef", 5))
         return( mulle_cpp_directive_ifdef);
      if( ! memcmp( name, "endif", 5))
         return( mulle_cpp_directive_endif);
      if( ! memcmp( name, "error", 5))
         return( mulle_cpp_directive_error);
      if( ! memcmp( name, "ident", 5))
         return( mulle_cpp_directive_ident);
      break;

   case 6 :
      if( ! memcmp( name, "define", 6))
         return( mulle_cpp_directive_define);
      if( ! memcmp( name, "ifndef", 6))
         return( mulle_cpp_directive_ifndef);
      if( ! memcmp( name, "import", 6))
         return( mulle_cpp_directive_import);
      if( ! memcmp( name, "pragma", 6))
         return( mulle_cpp_directive_pragma);
      break;

   case 7 :
      if( ! memcmp( name, "include", 7))
         return( mulle_cpp_directive_include);
      if( ! memcmp( name, "warning", 7))
         return( mulle_cpp_directive_warning);
      if( ! memcmp( name, "version", 7))
         return( mulle_cpp_directive_version);
      break;

   case 9 :
      if( ! memcmp( name, "extension", 9))
         return( mulle_cpp_directive_extension);
      break;

   case 12 :
      if( ! memcmp( name, "include_next", 12))
         return( mulle_cpp_directive_include_next);
      break;
   }
   return( mulle_cpp_directive_unknown);
}


struct mulle_cpp_cond
{
   struct mulle_cpp_cond   *next;
   int                     parent_active;
   int                     active;
   int                     taken;
   int                     seen_else;
   int                     is_else;   /* frame entered via #else (no cond) */
   size_t                  line;      /* line of the #if that opened the frame */
};

/* gcc-style include wrapper detection, ported from the Objective-C
 * implementation:
 *
 *    #ifndef KEY
 *    #define KEY
 *    ... everything ...
 *    #endif
 *
 * Only a file that consists of exactly that is registered as a wrapper, and a
 * later #include of it is skipped when KEY is still defined. bit 0 means
 * "inside the wrapper", so anything lexed while it is clear poisons the
 * detection. */
enum mulle_cpp_wrapper_state
{
   mulle_cpp_wrapper_poisoned = -1,
   mulle_cpp_wrapper_unknown  = 0x0,
   mulle_cpp_wrapper_ifndef   = 0x1,
   mulle_cpp_wrapper_define   = 0x3,
   mulle_cpp_wrapper_endif    = 0x4
};


struct mulle_cpp_source
{
   struct mulle_cpp_source   *next;
   struct mulle_cpp_lexer              lexer;
   const char                *name;
   const char                *path;      /* resolved path, NULL if unknown */
   int                       is_root;
   int                       seen_content;   /* content preceded #version */
   int                       seen_token;     /* a non-whitespace token was emitted */
   size_t                    directive_line; /* '#' line while one is consumed */
   struct mulle_cpp_cond     *cond;      /* conditional stack for this file */
   long                      line_offset; /* added to lexer line for #line */
   const char                *line_file;  /* overrides name for #line */
   long                      source_string; /* GLSL #line source string number */
   int                       wrapper_state; /* enum mulle_cpp_wrapper_state */
   const char                *wrapper_key;   /* the #ifndef macro, if any */
};

struct mulle_cpp_expansion
{
   struct mulle_cpp_expansion   *next;
   struct mulle_cpp_token       **tokens;
   size_t                       n;
   size_t                       i;
   struct mulle_cpp_macro       *macro;   /* decrement expanding on pop */
   uintptr_t                    line;     /* invocation-site line */
   const char                   *file;    /* invocation-site file */
};

struct mulle_cpp_name
{
   struct mulle_cpp_name   *next;
   char                    *name;
};


/* path -> #ifndef wrapper macro, learned while the header was scanned */
struct mulle_cpp_guard
{
   struct mulle_cpp_guard   *next;
   char                     *path;
   char                     *name;
};


struct mulle_cpp
{
   struct mulle_cpp_dialect       dialect;
   struct mulle_cpp_callbacks     callbacks;
   /* the kind of include the callback is answering; `normal` between calls */
   enum mulle_cpp_include_kind    include_kind;
   struct mulle_cpp_token_layout  token_layout;
   int                            simple_layout; /* no frontspace, no init */
   struct mulle_arena             arena;
   struct mulle_arena             token_arena; /* ephemeral tokens */
   struct mulle_allocator         *allocator;
   int                            reclaim_tokens;
   struct mulle_cpp_source        *source;    /* top of stack */
   int                            is_active;  /* cached; see recompute_active */
   struct mulle_cpp_macro         **macros;   /* chained hash buckets */
   size_t                         macros_size;
   size_t                         macros_count;
   struct mulle_cpp_expansion     *expansion; /* macro expansion stack */
   struct mulle_cpp_expansion     *prescan_stop; /* sentinel for arg prescan */
   struct mulle_cpp_token         **pushback; /* raw-token pushback (LIFO) */
   size_t                         npushback;
   size_t                         pushback_cap;
   /* vector for the tokens of the directive line being consumed, kept around
    * so a directive costs no malloc/free (the tokens live in the arenas) */
   struct mulle_cpp_token         **directive_tokens;
   size_t                         directive_tokens_cap;
   struct mulle_cpp_name          *imported;  /* #import / #pragma once */
   struct mulle_cpp_guard         *guards;    /* #ifndef wrapper per path */
   unsigned int                   errors;    /* error severity diagnostics */
   unsigned long                  counter;   /* __COUNTER__: per translation unit */
   /* Streaming fast path: at top level (no expansion/pushback) a token is
    * written into this reusable slot instead of the token arena. The caller
    * must consume it before the next call (guaranteed by reclaim mode).
    * `can_reuse` caches reclaim_tokens && !busy && !npushback && !expansion;
    * `busy` is set while expanding. */
   int                            busy;
   int                            can_reuse;
   /* set by every allocation from token_arena, cleared when it is rewound;
    * lets the top-level recycling skip a no-op rewind */
   int                            token_arena_dirty;
   /* FNV-1a hash of the identifier most recently produced by next_raw_token,
    * as computed by the lexer. Valid only until the next raw token; consumed by
    * the identifier macro lookup to avoid rehashing the token text. */
   unsigned int                   id_hash;
   struct mulle_cpp_extended_token reuse_token;
   struct mulle_cpp_lexer_range             reuse_ranges[ 2];
};

static struct mulle_cpp_macro  *
   _mulle_cpp_parse_define( struct mulle_cpp *cpp,
                           struct mulle_cpp_token **tokens, size_t n,
                           size_t i, int persistent, int user_defined);

size_t   mulle_cpp_token_get_bytes( struct mulle_cpp_token *token,
                                    char *dst, size_t max);

static int   _mulle_cpp_evaluate_tokens( struct mulle_cpp *cpp,
                                        struct mulle_cpp_token **tokens,
                                        size_t n, int *result,
                                        const char **diagp);

static void   _mulle_cpp_recompute_active( struct mulle_cpp *cpp);


static enum mulle_cpp_token_kind
   _mulle_cpp_token_kind_for_code( mulle_cpp_lexer_code_t code)
{
   /* state codes are small and contiguous (mulle_cpp_lexer_unknown .. mulle_cpp_lexer_ignored);
    * everything else carries a kind in the high byte. */
   static const uint8_t   state_kind[ n_mulle_cpp_lexer_states] =
   {
      [mulle_cpp_lexer_unknown]           = mulle_cpp_token_unknown,
      [mulle_cpp_lexer_eol_comment]       = mulle_cpp_token_unknown,
      [mulle_cpp_lexer_multiline_comment] = mulle_cpp_token_unknown,
      [mulle_cpp_lexer_whitespace]        = mulle_cpp_token_whitespace,
      [mulle_cpp_lexer_newline]           = mulle_cpp_token_newline,
      [mulle_cpp_lexer_eof]               = mulle_cpp_token_eof,
      [mulle_cpp_lexer_identifier]        = mulle_cpp_token_identifier,
      [mulle_cpp_lexer_number]            = mulle_cpp_token_number,
      [mulle_cpp_lexer_integer]           = mulle_cpp_token_number,
      [mulle_cpp_lexer_characters]        = mulle_cpp_token_characters,
      [mulle_cpp_lexer_string]            = mulle_cpp_token_string,
      [mulle_cpp_lexer_lozenge_string]    = mulle_cpp_token_string,
      [mulle_cpp_lexer_cpp]               = mulle_cpp_token_directive,
      [mulle_cpp_lexer_ignored]           = mulle_cpp_token_unknown
   };

   if( code < n_mulle_cpp_lexer_states)
      return( (enum mulle_cpp_token_kind) state_kind[ code]);
   if( mulle_cpp_lexer_code_get_kind( code) & (mulle_cpp_lexer_kind_operator | mulle_cpp_lexer_kind_normal))
      return( mulle_cpp_token_operator);
   return( mulle_cpp_token_unknown);
}


void   mulle_cpp_dialect_init( struct mulle_cpp_dialect *dialect,
                               enum mulle_cpp_dialect_kind kind)
{
   if( ! dialect)
      return;
   memset( dialect, 0, sizeof( *dialect));
   dialect->kind = kind;

   switch( kind)
   {
   case mulle_cpp_dialect_c :
      dialect->allow_include        = 1;
      dialect->allow_hash_operators = 1;
      dialect->allow_warning        = 1;
      break;

   case mulle_cpp_dialect_glsl_es_100 :
      dialect->allow_include        = 0;
      dialect->allow_hash_operators = 1;
      dialect->allow_version        = 1;
      dialect->allow_extension      = 1;
      dialect->allow_warning        = 0;
      break;

   case mulle_cpp_dialect_glsl_es_100_strict :
      dialect->allow_include        = 0;
      dialect->allow_hash_operators = 0;
      dialect->allow_version        = 1;
      dialect->allow_extension      = 1;
      dialect->allow_warning        = 0;
      break;
   }
}


static int   _mulle_cpp_dialect_is_glsl( struct mulle_cpp_dialect *dialect)
{
   return( dialect->kind == mulle_cpp_dialect_glsl_es_100 ||
           dialect->kind == mulle_cpp_dialect_glsl_es_100_strict);
}


static size_t   _mulle_cpp_current_line( struct mulle_cpp *cpp)
{
   if( ! cpp->source)
      return( 0);
   /* while a directive is consumed, report the line its '#' is on, not the
    * line the lexer has already advanced to */
   if( cpp->source->directive_line)
      return( cpp->source->directive_line);
   return( (size_t) (long) (_mulle_cpp_lexer_get_current_line( &cpp->source->lexer)
                            + cpp->source->line_offset));
}


/* The single place diagnostics enter the engine: it forwards to the callback
 * and remembers whether an error was reported, so the verdict does not live
 * in a frontend. */
static void   _mulle_cpp_diagnostic( struct mulle_cpp *cpp,
                                     const char *file, size_t line,
                                     size_t column, int severity,
                                     const char *message)
{
   /* counted even without a callback: an embedder that installs none must
    * still be able to ask mulle_cpp_has_error */
   if( severity >= 2)
      cpp->errors++;

   if( ! cpp->callbacks.diagnostic)
      return;
   (*cpp->callbacks.diagnostic)( cpp->callbacks.baton, file, line, column,
                                 severity, message);
}


static const char   *_mulle_cpp_diagnostic_file( struct mulle_cpp *cpp)
{
   return( cpp->source ? (cpp->source->line_file ? cpp->source->line_file
                                                 : cpp->source->name) : NULL);
}


static void   _mulle_cpp_error( struct mulle_cpp *cpp,
                                size_t line,
                                const char *message)
{
   _mulle_cpp_diagnostic( cpp, _mulle_cpp_diagnostic_file( cpp),
                          line, 0, 2, message);
}


/* A constraint that C only diagnoses (severity 1) but the GLSL presets reject
 * (severity 2): extra tokens after a directive, #undef of a predefined macro,
 * a non-identical redefinition. Keeping the split in one helper mirrors GCC,
 * which hard-errors on the identifier forms and warns on these. */
static void   _mulle_cpp_constraint( struct mulle_cpp *cpp,
                                     size_t line,
                                     const char *message)
{
   _mulle_cpp_diagnostic( cpp, _mulle_cpp_diagnostic_file( cpp), line, 0,
                          _mulle_cpp_dialect_is_glsl( &cpp->dialect) ? 2 : 1,
                          message);
}


/* GLSL ES 1.00 forbids a number of things C permits: no #include, no macro
 * # / ## operators, no variadic macros, one version only and that one first.
 * Report those as errors, but only for the GLSL dialects, so that C
 * preprocessing keeps its permissive behaviour. */
static void   _mulle_cpp_glsl_error( struct mulle_cpp *cpp,
                                     size_t line,
                                     const char *message)
{
   if( ! cpp || ! _mulle_cpp_dialect_is_glsl( &cpp->dialect))
      return;
   _mulle_cpp_error( cpp, line, message);
}


static void   _mulle_cpp_update_can_reuse( struct mulle_cpp *cpp)
{
   cpp->can_reuse = cpp->reclaim_tokens && ! cpp->busy &&
                    ! cpp->npushback && ! cpp->expansion;
}


MULLE_C_NONNULL_RETURN
struct mulle_cpp   *mulle_cpp_create( struct mulle_cpp_config config)
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_dialect   defaults;

   cpp = mulle_allocator_calloc( config.allocator, 1, sizeof( *cpp));

   /* if the caller set no dialect flags at all, use the kind's defaults */
   if( ! (config.dialect.allow_include ||
          config.dialect.allow_hash_operators ||
          config.dialect.allow_trigraphs ||
          config.dialect.allow_version ||
          config.dialect.allow_extension ||
          config.dialect.allow_warning))
   {
      mulle_cpp_dialect_init( &defaults, config.dialect.kind);
      config.dialect = defaults;
   }

   cpp->allocator    = config.allocator;
   cpp->dialect      = config.dialect;
   cpp->callbacks    = config.callbacks;
   cpp->token_layout = config.token_layout;
   if( ! cpp->token_layout.alignment)
      cpp->token_layout.alignment = sizeof( void *);
   cpp->simple_layout = cpp->token_layout.frontspace == 0 &&
                        cpp->token_layout.init == NULL;

   _mulle_arena_init( &cpp->arena,
                      config.arena_pagesize ? config.arena_pagesize
                                             : MULLE_CPP_DEFAULT_ARENA_PAGESIZE,
                      config.allocator);
   _mulle_arena_init( &cpp->token_arena,
                      config.token_arena_pagesize ? config.token_arena_pagesize
                                                  : MULLE_CPP_DEFAULT_TOKEN_ARENA_PAGESIZE,
                      config.allocator);
   cpp->reclaim_tokens = config.reclaim_tokens;
   _mulle_cpp_update_can_reuse( cpp);

   if( cpp->dialect.kind == mulle_cpp_dialect_glsl_es_100 ||
       cpp->dialect.kind == mulle_cpp_dialect_glsl_es_100_strict)
   {
      mulle_cpp_define_macro( cpp, "GL_ES=1");
      mulle_cpp_define_macro( cpp, "__VERSION__=100");
   }

   return( cpp);
}


struct mulle_arena   *mulle_cpp_get_arena( struct mulle_cpp *cpp)
{
   return( cpp ? &cpp->arena : NULL);
}


const char   *mulle_cpp_get_source_name( struct mulle_cpp *cpp)
{
   if( ! cpp || ! cpp->source)
      return( NULL);
   return( cpp->source->line_file ? cpp->source->line_file
                                  : cpp->source->name);
}


enum mulle_cpp_include_kind   mulle_cpp_current_include_kind( struct mulle_cpp *cpp)
{
   return( cpp ? cpp->include_kind : mulle_cpp_include_normal);
}


int   mulle_cpp_has_error( struct mulle_cpp *cpp)
{
   return( cpp ? (int) cpp->errors : 0);
}


MULLE_C_NONNULL_RETURN
MULLE_C_NONNULL_FIRST
static inline void   *_mulle_cpp_alloc( struct mulle_cpp *cpp,
                                       size_t size,
                                       unsigned int alignment)
{
   /* These are programmer errors, not recoverable runtime conditions. Route
    * them through the fail vector (terminal) so a bogus size never yields a
    * NULL that callers would have to check. */
   assert( size);
   assert( alignment);
   return( _mulle_arena_alloc( &cpp->arena, size, alignment));
}


// external use
MULLE_C_NONNULL_RETURN
void   *mulle_cpp_alloc( struct mulle_cpp *cpp,
                                       size_t size,
                                       unsigned int alignment)
{
   /* These are programmer errors, not recoverable runtime conditions. Route
    * them through the fail vector (terminal) so a bogus size never yields a
    * NULL that callers would have to check. */
   if( ! cpp)
      _mulle_allocator_abort( NULL, NULL, size);
   if( ! size)
      _mulle_allocator_abort( cpp->allocator, NULL, 0);
   if( ! alignment)
      alignment = sizeof( void *);

   return( _mulle_cpp_alloc( cpp, size, alignment));
}


/* ephemeral allocation: reclaimed between top-level tokens in reclaim mode */
MULLE_C_NONNULL_FIRST
static inline void   *
   _mulle_cpp_alloc_token_mem( struct mulle_cpp *cpp,
                               size_t size,
                               unsigned int alignment)
{
   assert( size);
   assert( alignment);
   cpp->token_arena_dirty = 1;
   return( _mulle_arena_alloc( &cpp->token_arena, size, alignment));
}


static void   _mulle_cpp_source_free( struct mulle_cpp_source *source,
                                      struct mulle_allocator *allocator)
{
   if( source)
   {
      mulle_cpp_lexer_done( &source->lexer);
      mulle_allocator_free( allocator, source);
   }
}


void   mulle_cpp_destroy( struct mulle_cpp *cpp)
{
   struct mulle_cpp_source   *source;
   struct mulle_cpp_source   *next;

   if( ! cpp)
      return;

   for( source = cpp->source; source; source = next)
   {
      next = source->next;
      _mulle_cpp_source_free( source, cpp->allocator);
   }
   mulle_allocator_free( cpp->allocator, cpp->pushback);
   mulle_allocator_free( cpp->allocator, cpp->directive_tokens);
   _mulle_arena_done( &cpp->token_arena);
   _mulle_arena_done( &cpp->arena);
   mulle_allocator_free( cpp->allocator, cpp);
}


static char   *_mulle_cpp_strdup( struct mulle_cpp *cpp, const char *s,
                                 size_t length);


static void   _mulle_cpp_add_guard( struct mulle_cpp *cpp,
                                    const char *path, const char *name);


static int   _mulle_cpp_push_source( struct mulle_cpp *cpp,
                                     const char *name,
                                     const char *path,
                                     const void *bytes,
                                     size_t length)
{
   struct mulle_cpp_source   *source;

   if( ! cpp || ! bytes)
      return( mulle_cpp_error);

   source = mulle_allocator_calloc( cpp->allocator, 1, sizeof( *source));

   source->name     = name ? _mulle_cpp_strdup( cpp, name, strlen( name)) : NULL;
   source->path     = path ? _mulle_cpp_strdup( cpp, path, strlen( path)) : NULL;
   source->is_root  = (cpp->source == NULL);
   /* the translation unit itself is never a wrapper */
   source->wrapper_state = source->is_root ? mulle_cpp_wrapper_poisoned
                                          : mulle_cpp_wrapper_unknown;
   source->next     = cpp->source;
   mulle_cpp_lexer_init( &source->lexer, (char *) bytes, length,
               _mulle_arena_get_allocator( &cpp->arena));
   if( _mulle_cpp_dialect_is_glsl( &cpp->dialect))
      _mulle_cpp_lexer_set_mode( &source->lexer, mulle_cpp_lexer_mode_caret_caret);
   cpp->source = source;
   _mulle_cpp_recompute_active( cpp);
   return( mulle_cpp_ok);
}


int   mulle_cpp_push_source( struct mulle_cpp *cpp,
                             const char *name,
                             const void *bytes,
                             size_t length)
{
   return( _mulle_cpp_push_source( cpp, name, NULL, bytes, length));
}


int   mulle_cpp_push_source_with_path( struct mulle_cpp *cpp,
                                       const char *name,
                                       const char *path,
                                       const void *bytes,
                                       size_t length)
{
   return( _mulle_cpp_push_source( cpp, name, path, bytes, length));
}


int   mulle_cpp_pop_source( struct mulle_cpp *cpp)
{
   struct mulle_cpp_source   *source;
   struct mulle_cpp_cond     *cond;

   if( ! cpp || ! cpp->source)
      return( mulle_cpp_error);

   source = cpp->source;

   /* a source that ends with an open #if group is malformed; report the
    * outermost unclosed directive, as that is where the group began */
   cond = source->cond;
   if( cond)
   {
      while( cond->next)
         cond = cond->next;
      _mulle_cpp_error( cpp, cond->line, "unterminated #if");
   }
   cpp->source = source->next;
   /* only a file that ended right after the wrapper's #endif is a wrapper */
   if( source->wrapper_state == mulle_cpp_wrapper_endif &&
       source->path && source->wrapper_key)
      _mulle_cpp_add_guard( cpp, source->path, source->wrapper_key);
   _mulle_cpp_source_free( source, cpp->allocator);
   _mulle_cpp_recompute_active( cpp);
   return( mulle_cpp_ok);
}


/* Fast path for the default layout and the common single, non-spliced token:
 * no frontspace, no init callback, one trailing range. Avoids the layout
 * math, extended-token branch and init indirection of the general allocator. */
MULLE_C_NONNULL_FIRST
static inline struct mulle_cpp_token  *
   _mulle_cpp_alloc_token_common( struct mulle_cpp *cpp)
{
   struct mulle_cpp_token   *token;
   char                     *base;

   cpp->token_arena_dirty = 1;
   base  = _mulle_arena_alloc( &cpp->token_arena,
                               sizeof( struct mulle_cpp_token) +
                                  sizeof( struct mulle_cpp_lexer_range),
                               _Alignof( struct mulle_cpp_token));
   token = (struct mulle_cpp_token *) base;
   token->ranges = (struct mulle_cpp_lexer_range *) (token + 1);
   return( token);
}


/*
 * Allocate a token payload from the arena, reserving `frontspace` bytes in
 * front of it for the host's metadata (e.g. an Objective-C object header).
 * The returned pointer is the payload (== object) pointer.
 */
static struct mulle_cpp_token  *
   _mulle_cpp_alloc_token_arena( struct mulle_cpp *cpp,
                                struct mulle_arena *arena,
                                size_t nranges, uint32_t extra_newlines);

/*
 * Allocate a token from `arena`. When `nranges == 1` and `extra_newlines == 0`
 * this is the compact common token: `nranges` mulle_cpp_lexer_range slots are reserved
 * directly behind the payload and `token->ranges` points at them (a single
 * arena allocation). Otherwise a `struct mulle_cpp_extended_token` is allocated
 * (also with the ranges trailing it) and flagged MULLE_CPP_TOKEN_EXTENDED.
 */
static struct mulle_cpp_token  *
   _mulle_cpp_alloc_token_arena( struct mulle_cpp *cpp,
                                struct mulle_arena *arena,
                                size_t nranges, uint32_t extra_newlines)
{
   struct mulle_cpp_token_layout   *layout;
   struct mulle_cpp_token          *token;
   unsigned int                    alignment;
   size_t                          frontspace;
   size_t                          payload;
   size_t                          total;
   char                            *base;
   int                             extended;

   layout    = &cpp->token_layout;
   alignment = (unsigned int) layout->alignment;

   extended = (nranges != 1) || extra_newlines;

   /* keep the payload aligned: frontspace must be a multiple of alignment */
   frontspace = (layout->frontspace + alignment - 1) & ~(size_t) (alignment - 1);
   payload    = extended ? sizeof( struct mulle_cpp_extended_token)
                         : sizeof( struct mulle_cpp_token);
   total      = frontspace + payload;
   if( nranges)
      total += nranges * sizeof( struct mulle_cpp_lexer_range);

   /* The arena hands out zeroed memory (fresh pages are calloc'd, reclaimed
    * pages are zeroed on reuse), so calloc and alloc are equally cheap; use
    * calloc to also zero any host frontspace for object-header initialization. */
   if( arena == &cpp->token_arena)
      cpp->token_arena_dirty = 1;
   base = _mulle_arena_calloc( arena, total, alignment);

   token = (struct mulle_cpp_token *) (base + frontspace);
   if( layout->init)
      (*layout->init)( base, token, layout->baton);

   if( extended)
   {
      struct mulle_cpp_extended_token   *ext;

      ext                  = (struct mulle_cpp_extended_token *) token;
      ext->extra_newlines  = extra_newlines;
      ext->nranges         = nranges;
      token->flags        |= MULLE_CPP_TOKEN_EXTENDED;
   }
   if( nranges)
      token->ranges = (struct mulle_cpp_lexer_range *) ((char *) token + payload);
   return( token);
}


/*
 * Copy the lexer's current token ranges into the arena and build a
 * mulle_cpp_token. The source buffer outlives the token, so the ranges stay
 * valid. The token itself lives in the arena.
 */
static struct mulle_cpp_token  *
   _mulle_cpp_make_token( struct mulle_cpp *cpp, struct mulle_cpp_lexer *l)
{
   struct mulle_cpp_token            *token;
   struct mulle_cpp_lexer_rangearray           *ranges;
   struct mulle_cpp_lexer_rangearrayenumerator rover;
   struct mulle_cpp_lexer_range                range;
   struct mulle_cpp_lexer_range                *dst;
   size_t                            n;
   size_t                            i;

   ranges = &l->token.ranges;
   n      = _mulle_cpp_lexer_rangearray_get_count( ranges);

   if( cpp->simple_layout && n == 1 && ! l->token.extra_newlines)
      token = _mulle_cpp_alloc_token_common( cpp);
   else
      token = _mulle_cpp_alloc_token_arena( cpp, &cpp->token_arena, n,
                                           (uint32_t) l->token.extra_newlines);

   token->code           = l->token.code;
   token->kind           = _mulle_cpp_token_kind_for_code( l->token.code);
   token->line           = _mulle_cpp_lexer_get_current_line( l);
   /* file stays NULL: the arena hands out zeroed memory */
   if( cpp->source)
   {
      token->line += cpp->source->line_offset;
      token->file  = cpp->source->line_file ? cpp->source->line_file
                                            : cpp->source->name;
   }

   if( n)
   {
      /* the range slots live directly behind the token payload; the arena
       * already pointed token->ranges at them (and zeroed it when n == 0) */
      dst = token->ranges;

      if( n == 1)
      {
         /* overwhelmingly the common case: copy the single range directly
          * instead of going through the enumerator */
         dst[ 0] = *_mulle_cpp_lexer_rangearray_get( ranges, 0);
      }
      else
      {
         rover = mulle_cpp_lexer_rangearray_enumerate( ranges);
         i     = 0;
         while( _mulle_cpp_lexer_rangearrayenumerator_next( &rover, &range))
            dst[ i++] = range;
         mulle_cpp_lexer_rangearrayenumerator_done( &rover);
      }
   }
   return( token);
}


/* Build a token from the lexer whose range bytes are deep-copied into the
 * given arena, so it survives the source buffer being popped. Used to gather
 * #define bodies straight into the persistent arena. */
static struct mulle_cpp_token  *
   _mulle_cpp_make_token_persist( struct mulle_cpp *cpp, struct mulle_cpp_lexer *l,
                                  struct mulle_arena *arena)
{
   struct mulle_cpp_token            *token;
   struct mulle_cpp_lexer_rangearray           *ranges;
   struct mulle_cpp_lexer_rangearrayenumerator rover;
   struct mulle_cpp_lexer_range                range;
   struct mulle_cpp_lexer_range                *dst;
   size_t                            n;
   size_t                            i;
   size_t                            total;
   size_t                            length;
   char                              *bytes;

   ranges = &l->token.ranges;
   n      = _mulle_cpp_lexer_rangearray_get_count( ranges);

   length = 0;
   rover  = mulle_cpp_lexer_rangearray_enumerate( ranges);
   while( _mulle_cpp_lexer_rangearrayenumerator_next( &rover, &range))
      length += (size_t) (range.end - range.start);
   mulle_cpp_lexer_rangearrayenumerator_done( &rover);

   total = sizeof( struct mulle_cpp_token) + n * sizeof( struct mulle_cpp_lexer_range) + length;
   token = (struct mulle_cpp_token *) _mulle_arena_alloc( arena, total,
                                                          _Alignof( struct mulle_cpp_token));
   token->ranges = (struct mulle_cpp_lexer_range *) (token + 1);
   bytes         = (char *) (token->ranges + n);

   dst    = token->ranges;
   length = 0;
   if( n == 1)
   {
      range      = *_mulle_cpp_lexer_rangearray_get( ranges, 0);
      dst[ 0].start = &bytes[ 0];
      dst[ 0].end   = &bytes[ 0] + (range.end - range.start);
      memcpy( bytes, range.start, (size_t) (range.end - range.start));
   }
   else
   {
      rover = mulle_cpp_lexer_rangearray_enumerate( ranges);
      i     = 0;
      while( _mulle_cpp_lexer_rangearrayenumerator_next( &rover, &range))
      {
         size_t   nbytes;

         nbytes         = (size_t) (range.end - range.start);
         dst[ i].start  = &bytes[ length];
         dst[ i].end    = &bytes[ length] + nbytes;
         memcpy( &bytes[ length], range.start, nbytes);
         length        += nbytes;
         i++;
      }
      mulle_cpp_lexer_rangearrayenumerator_done( &rover);
   }

   token->code = l->token.code;
   token->kind = _mulle_cpp_token_kind_for_code( l->token.code);
   token->line = _mulle_cpp_lexer_get_current_line( l);
   if( cpp->source)
   {
      token->line += cpp->source->line_offset;
      token->file  = cpp->source->line_file ? cpp->source->line_file
                                            : cpp->source->name;
   }
   return( token);
}


/* Streaming fast path: fill the engine's reusable token slot from the lexer
 * instead of allocating from the token arena. Only valid for the token that is
 * returned to the caller at top level and consumed before the next call; the
 * ranges are copied into cpp->reuse_ranges because the lexer's range buffer is
 * reused on the next _mulle_cpp_lexer_next. Falls back to the arena when the token does
 * not fit (more than 2 ranges). */
static struct mulle_cpp_token  *
   _mulle_cpp_make_token_reuse( struct mulle_cpp *cpp, struct mulle_cpp_lexer *l)
{
   struct mulle_cpp_token            *token;
   struct mulle_cpp_lexer_rangearray           *ranges;
   struct mulle_cpp_lexer_rangearrayenumerator rover;
   struct mulle_cpp_lexer_range                range;
   size_t                            n;
   size_t                            i;

   ranges = &l->token.ranges;
   n      = _mulle_cpp_lexer_rangearray_get_count( ranges);
   if( n > 2)
      return( NULL);

   token = (struct mulle_cpp_token *) &cpp->reuse_token;
   /* The slot is reused, so every field is written explicitly. Only the
    * extended tail is touched when the token actually needs it. */
   token->ranges = cpp->reuse_ranges;
   token->code   = l->token.code;
   token->kind   = _mulle_cpp_token_kind_for_code( l->token.code);
   token->line   = _mulle_cpp_lexer_get_current_line( l);
   token->file   = NULL;
   if( cpp->source)
   {
      token->line += cpp->source->line_offset;
      token->file  = cpp->source->line_file ? cpp->source->line_file
                                            : cpp->source->name;
   }

   if( n != 1 || l->token.extra_newlines)
   {
      token->flags                   = MULLE_CPP_TOKEN_EXTENDED;
      cpp->reuse_token.extra_newlines = l->token.extra_newlines;
      cpp->reuse_token.nranges        = n;
   }
   else
      token->flags = 0;

   if( n == 1)
   {
      cpp->reuse_ranges[ 0] = *_mulle_cpp_lexer_rangearray_get( ranges, 0);
   }
   else if( n)
   {
      rover = mulle_cpp_lexer_rangearray_enumerate( ranges);
      i     = 0;
      while( _mulle_cpp_lexer_rangearrayenumerator_next( &rover, &range))
         cpp->reuse_ranges[ i++] = range;
      mulle_cpp_lexer_rangearrayenumerator_done( &rover);
   }
   return( token);
}


/*
 * Deep-copy a token into the arena: both the range descriptors and the bytes
 * they point to. This is what macro bodies use, so they do not depend on the
 * lifetime of the source buffer they were parsed from.
 */
static struct mulle_cpp_token  *
   _mulle_cpp_copy_token_arena( struct mulle_cpp *cpp,
                               struct mulle_cpp_token *src,
                               struct mulle_arena *arena)
{
   struct mulle_cpp_token   *token;
   struct mulle_cpp_lexer_range       *dst;
   char                     *bytes;
   size_t                   nranges;
   size_t                   length;
   size_t                   i;

   nranges = mulle_cpp_token_get_nranges( src);

   /* Fast path: default layout, single-range token. Lay the token, its one
    * range slot and the copied bytes out contiguously in a single arena
    * allocation instead of the general token allocator plus a second block. */
   if( cpp->simple_layout && nranges == 1 &&
       ! (src->flags & MULLE_CPP_TOKEN_EXTENDED))
   {
      struct mulle_cpp_lexer_range   *srange;

      srange = mulle_cpp_token_get_range( src, 0);
      length = (size_t) (srange->end - srange->start);

      if( arena == &cpp->token_arena)
         cpp->token_arena_dirty = 1;
      token = (struct mulle_cpp_token *)
                 _mulle_arena_alloc( arena,
                                     sizeof( struct mulle_cpp_token) +
                                        sizeof( struct mulle_cpp_lexer_range) + length,
                                     _Alignof( struct mulle_cpp_token));
      token->ranges = (struct mulle_cpp_lexer_range *) (token + 1);
      bytes         = (char *) (token->ranges + 1);

      dst        = token->ranges;
      dst->start = bytes;
      dst->end   = bytes + length;
      memcpy( bytes, srange->start, length);

      token->code  = src->code;
      token->kind  = src->kind;
      token->line  = src->line;
      token->file  = src->file;
      token->flags = src->flags & MULLE_CPP_TOKEN_NO_EXPAND;
      return( token);
   }

   /* allocate the copy with the same shape and the same number of trailing
    * range slots; the bytes they point at are deep-copied below */
   token = _mulle_cpp_alloc_token_arena( cpp, arena, nranges,
                                        mulle_cpp_token_get_extra_newlines( src));

   token->code  = src->code;
   token->kind  = src->kind;
   token->line  = src->line;
   token->file  = src->file;
   token->flags |= src->flags & MULLE_CPP_TOKEN_NO_EXPAND;

   if( ! nranges)
      return( token);

   length = mulle_cpp_token_get_length( src);
   bytes  = _mulle_arena_alloc( arena, length ? length : 1, 1);

   dst    = token->ranges;
   length = 0;
   for( i = 0; i < nranges; i++)
   {
      size_t   n;

      struct mulle_cpp_lexer_range   *srange;

      srange = mulle_cpp_token_get_range( src, i);
      n = (size_t) (srange->end - srange->start);
      memcpy( &bytes[ length], srange->start, n);
      dst[ i].start = &bytes[ length];
      dst[ i].end   = &bytes[ length] + n;
      length       += n;
   }
   return( token);
}


/*
 * A macro name read while its own macro is being replaced is painted blue: it
 * must stay unexpanded even after the replacement frame that produced it has
 * been popped and the token is rescanned from a parent frame. Copy the token
 * (the macro body is shared and must not be mutated) and flag the copy.
 */
static struct mulle_cpp_token  *
   _mulle_cpp_paint_token( struct mulle_cpp *cpp, struct mulle_cpp_token *t)
{
   struct mulle_cpp_token   *copy;

   if( t->flags & MULLE_CPP_TOKEN_NO_EXPAND)
      return( t);

   copy = _mulle_cpp_copy_token_arena( cpp, t, &cpp->token_arena);
   if( ! copy)
      return( NULL);
   copy->flags |= MULLE_CPP_TOKEN_NO_EXPAND;
   return( copy);
}


static char   *_mulle_cpp_strdup( struct mulle_cpp *cpp,
                                  const char *s,
                                  size_t length)
{
   char   *dst;

   dst = _mulle_cpp_alloc( cpp, length + 1, 1);
   memcpy( dst, s, length);
   dst[ length] = 0;
   return( dst);
}


/* deep-copy a token's bytes into a fresh NUL-terminated arena string, with no
 * fixed-size intermediate that could truncate a long identifier */
static char   *_mulle_cpp_strdup_token( struct mulle_cpp *cpp,
                                        struct mulle_cpp_token *t)
{
   size_t                        i;
   size_t                        nranges;
   size_t                        length;
   size_t                        pos;
   size_t                        len;
   char                          *dst;
   struct mulle_cpp_lexer_range  *range;

   nranges = mulle_cpp_token_get_nranges( t);
   length  = 0;
   for( i = 0; i < nranges; i++)
   {
      range   = mulle_cpp_token_get_range( t, i);
      length += (size_t) (range->end - range->start);
   }

   dst = _mulle_cpp_alloc( cpp, length + 1, 1);
   pos = 0;
   for( i = 0; i < nranges; i++)
   {
      range = mulle_cpp_token_get_range( t, i);
      len   = (size_t) (range->end - range->start);
      memcpy( &dst[ pos], range->start, len);
      pos  += len;
   }
   dst[ length] = 0;
   return( dst);
}


/* the hash of a macro name is the lexer's, so that a token's hash can be used
 * for the lookup. Never hand roll these: mulle-data owns the implementation. */
static unsigned int   _mulle_cpp_macro_hash( const char *s)
{
   return( (unsigned int) _mulle_fnv1a_32( (void *) s, strlen( s)));
}


static unsigned int   _mulle_cpp_macro_hash_len( const char *s, size_t len)
{
   return( (unsigned int) _mulle_fnv1a_chained_32( (void *) s, len,
                                                   MULLE_FNV1A_32_INIT));
}


static void   _mulle_cpp_rehash_macros( struct mulle_cpp *cpp, size_t newsize)
{
   struct mulle_cpp_macro   **table;
   struct mulle_cpp_macro   *macro;
   struct mulle_cpp_macro   *next;
   size_t                   i;
   unsigned int             idx;

   table = _mulle_cpp_alloc( cpp, newsize * sizeof( *table), sizeof( void *));

   for( i = 0; i < cpp->macros_size; i++)
   {
      for( macro = cpp->macros[ i]; macro; macro = next)
      {
         next        = macro->next;
         idx         = macro->hash % newsize;
         macro->next = table[ idx];
         table[ idx] = macro;
      }
   }
   cpp->macros      = table;
   cpp->macros_size = newsize;
}


static int   _mulle_cpp_is_ignorable_token( struct mulle_cpp_token *t)
{
   return( mulle_cpp_token_is_space( t) ||
           t->code == mulle_cpp_lexer_eol_comment ||
           t->code == mulle_cpp_lexer_multiline_comment);
}


/* Compare the byte content of two tokens without materialising them; a token
 * may span several ranges (e.g. after a backslash-newline splice). */
static int   _mulle_cpp_token_same_bytes( struct mulle_cpp_token *a,
                                          struct mulle_cpp_token *b)
{
   struct mulle_cpp_lexer_range   *ra;
   struct mulle_cpp_lexer_range   *rb;
   size_t                         na;
   size_t                         nb;
   size_t                         ia;
   size_t                         ib;
   const char                     *pa;
   const char                     *ea;
   const char                     *pb;
   const char                     *eb;

   na = mulle_cpp_token_get_nranges( a);
   nb = mulle_cpp_token_get_nranges( b);
   ia = 0;
   ib = 0;
   ra = na ? mulle_cpp_token_get_range( a, 0) : NULL;
   rb = nb ? mulle_cpp_token_get_range( b, 0) : NULL;
   pa = ra ? ra->start : NULL;
   ea = ra ? ra->end : NULL;
   pb = rb ? rb->start : NULL;
   eb = rb ? rb->end : NULL;

   for( ;;)
   {
      while( pa && pa == ea)
      {
         if( ++ia >= na)
         {
            pa = ea = NULL;
            break;
         }
         ra = mulle_cpp_token_get_range( a, ia);
         pa = ra->start;
         ea = ra->end;
      }
      while( pb && pb == eb)
      {
         if( ++ib >= nb)
         {
            pb = eb = NULL;
            break;
         }
         rb = mulle_cpp_token_get_range( b, ib);
         pb = rb->start;
         eb = rb->end;
      }
      if( ! pa || ! pb)
         return( pa == pb);
      if( *pa != *pb)
         return( 0);
      pa++;
      pb++;
   }
}


/* C11 6.10.3 identity: same kind, same parameters, same body token sequence.
 * Whitespace and comments never take part in the comparison. */
static int   _mulle_cpp_macro_identical( struct mulle_cpp_macro *a,
                                         struct mulle_cpp_macro *b)
{
   struct mulle_cpp_token   *ta;
   struct mulle_cpp_token   *tb;
   size_t                   ia;
   size_t                   ib;
   size_t                   j;
   int                      gapa;
   int                      gapb;

   if( a->is_function != b->is_function ||
       a->is_variadic != b->is_variadic ||
       a->nparams != b->nparams)
      return( 0);

   for( j = 0; j < a->nparams; j++)
      if( strcmp( a->params[ j], b->params[ j]))
         return( 0);

   /* C11 6.10.3p2: two replacement lists are identical when they consist of
    * the same preprocessing tokens with the same presence or absence of
    * whitespace between them - any run of whitespace equals any other run, but
    * `A - B` and `A-B` are different definitions. Translation phase 3 replaces
    * a comment with one space, so a comment counts as whitespace too. Track a
    * gap flag rather than skipping the separators outright. */
   ia   = 0;
   ib   = 0;
   gapa = 0;
   gapb = 0;
   for( ;;)
   {
      while( ia < a->nbody && _mulle_cpp_is_ignorable_token( a->body[ ia]))
      {
         ia++;
         gapa = 1;
      }
      while( ib < b->nbody && _mulle_cpp_is_ignorable_token( b->body[ ib]))
      {
         ib++;
         gapb = 1;
      }
      if( ia >= a->nbody || ib >= b->nbody)
         return( ia >= a->nbody && ib >= b->nbody);
      if( gapa != gapb)
         return( 0);
      ta = a->body[ ia];
      tb = b->body[ ib];
      if( ta->kind != tb->kind || ! _mulle_cpp_token_same_bytes( ta, tb))
         return( 0);
      ia++;
      ib++;
      gapa = 0;
      gapb = 0;
   }
}


static int   _mulle_cpp_install_macro( struct mulle_cpp *cpp,
                                      struct mulle_cpp_macro *macro)
{
   unsigned int             idx;
   struct mulle_cpp_macro   *p;
   struct mulle_cpp_macro   **pp;

   if( ! cpp->macros)
   {
      cpp->macros      = _mulle_cpp_alloc( cpp,
                                           64 * sizeof( *cpp->macros),
                                           sizeof( void *));
      cpp->macros_size = 64;
   }

   /* A redefinition is only a constraint violation when it is not identical
    * to the previous one (C11 6.10.3, imported by GLSL ES 1.00). C warns, the
    * GLSL presets reject. */
   for( p = cpp->macros[ macro->hash % cpp->macros_size]; p; p = p->next)
      if( p->hash == macro->hash && ! strcmp( p->name, macro->name))
      {
         if( ! _mulle_cpp_macro_identical( p, macro))
         {
            mulle_sprintf_do( message, "redefinition of macro \"%s\"",
                              macro->name)
            {
               _mulle_cpp_constraint( cpp, _mulle_cpp_current_line( cpp),
                                      message);
            }
         }
         break;
      }

   /* keep the chains short: grow when the load factor exceeds 4 */
   if( cpp->macros_count >= cpp->macros_size * 4)
      _mulle_cpp_rehash_macros( cpp, cpp->macros_size * 2);

   idx = macro->hash % cpp->macros_size;

   /* last definition wins: unlink any previous definition of this name */
   for( pp = &cpp->macros[ idx]; (p = *pp); pp = &p->next)
   {
      if( p->hash == macro->hash && ! strcmp( p->name, macro->name))
      {
         *pp = p->next;
         cpp->macros_count--;
         break;
      }
   }

   macro->next       = cpp->macros[ idx];
   cpp->macros[ idx] = macro;
   cpp->macros_count++;
   return( mulle_cpp_ok);
}


/* lookup with a caller-supplied hash and a known-length name span. The name
 * need not be NUL-terminated. */
static struct mulle_cpp_macro  *
   _mulle_cpp_find_macro_hash_len( struct mulle_cpp *cpp,
                                   const char *name, size_t len,
                                   unsigned int hash)
{
   unsigned int             idx;
   struct mulle_cpp_macro   *macro;

   if( ! cpp->macros_count)
      return( NULL);

   idx = hash % cpp->macros_size;
   for( macro = cpp->macros[ idx]; macro; macro = macro->next)
      if( macro->hash == hash &&
          strlen( macro->name) == len &&
          ! memcmp( macro->name, name, len))
         return( macro);
   return( NULL);
}


/* lookup with a caller-supplied hash (e.g. the lexer's). The name must still
 * be a NUL-terminated string for the bucket strcmp. */
static struct mulle_cpp_macro  *
   _mulle_cpp_find_macro_hash( struct mulle_cpp *cpp,
                               const char *name, unsigned int hash)
{
   return( _mulle_cpp_find_macro_hash_len( cpp, name, strlen( name), hash));
}


struct mulle_cpp_macro   *mulle_cpp_find_macro( struct mulle_cpp *cpp,
                                                const char *name)
{
   if( ! cpp || ! cpp->macros || ! name)
      return( NULL);
   /* no macros defined: skip hashing every identifier (the common case for
    * plain source with no #define) */
   if( ! cpp->macros_count)
      return( NULL);

   return( _mulle_cpp_find_macro_hash( cpp, name, _mulle_cpp_macro_hash( name)));
}


int   mulle_cpp_undef_macro( struct mulle_cpp *cpp, const char *name)
{
   unsigned int             idx;
   struct mulle_cpp_macro   *p;
   struct mulle_cpp_macro   **pp;

   if( ! cpp || ! cpp->macros || ! name)
      return( mulle_cpp_ok);

   idx = _mulle_cpp_macro_hash( name) % cpp->macros_size;
   for( pp = &cpp->macros[ idx]; (p = *pp); pp = &p->next)
   {
      if( ! strcmp( p->name, name))
      {
         *pp = p->next;
         break;
      }
   }
   return( mulle_cpp_ok);
}


/*
 * Install a definition given in -D form: "FOO", "FOO=bar" or
 * "FOO(x,y)=x+y". We turn it into "FOO(x,y) x+y" and lex that as a macro
 * signature plus body, then reuse the #define parser. A bare "FOO" means
 * "FOO=1", as it does for clang and gcc: leaving the body empty would make
 * `#if FOO` false.
 */
int   mulle_cpp_define_macro( struct mulle_cpp *cpp, const char *definition)
{
   struct mulle_cpp_token     **tokens;
   struct mulle_cpp_token     *token;
   struct mulle_cpp_lexer               l;
   const char                 *eq;
   const char                 *body;
   size_t                     len;
   size_t                     n;
   size_t                     capacity;
   mulle_cpp_lexer_code_t               code;
   int                        rval;

   if( ! cpp || ! definition)
      return( mulle_cpp_error);

   eq   = strchr( definition, '=');
   body = eq ? eq + 1 : NULL;

   len  = strlen( definition);

   tokens   = NULL;
   n        = 0;
   capacity = 0;
   rval     = mulle_cpp_ok;

   mulle_alloca_do( text, char, len + 3)
   {
      if( eq)
      {
         memcpy( text, definition, (size_t) (eq - definition));
         text[ eq - definition] = ' ';
         strcpy( &text[ eq - definition + 1], body);
      }
      else
      {
         memcpy( text, definition, len);
         strcpy( &text[ len], " 1");
      }

      mulle_cpp_lexer_init( &l, text, strlen( text), cpp->allocator);
      if( _mulle_cpp_dialect_is_glsl( &cpp->dialect))
         _mulle_cpp_lexer_set_mode( &l, mulle_cpp_lexer_mode_caret_caret);

      for( ;;)
      {
         _mulle_cpp_lexer_next( &l);
         code = _mulle_cpp_lexer_get_code( &l);
         if( mulle_cpp_lexer_code_is_eof( code) || mulle_cpp_lexer_code_is_newline( code))
            break;

         token = _mulle_cpp_make_token( cpp, &l);
         if( ! token)
         {
            rval = mulle_cpp_error;
            break;
         }
         if( n == capacity)
         {
            struct mulle_cpp_token   **grown;
            size_t                   newcap;

            newcap = capacity ? capacity * 2 : 16;
            grown  = mulle_allocator_realloc( cpp->allocator, tokens, newcap * sizeof( *grown));
            tokens   = grown;
            capacity = newcap;
         }
         tokens[ n++] = token;
      }

      if( rval == mulle_cpp_ok)
      {
         if( ! _mulle_cpp_parse_define( cpp, tokens, n, 0, 0, 0))
            rval = mulle_cpp_error;
      }

      mulle_cpp_lexer_done( &l);
   }

   mulle_allocator_free( cpp->allocator, tokens);
   return( rval);
}


static int   _mulle_cpp_token_is_code( struct mulle_cpp_token *t, mulle_cpp_lexer_code_t code)
{
   return( t && t->code == code);
}


/* Return a pointer to the token's text and its length, avoiding a copy
 * for the common single-range token (whose span is contiguous, stable source
 * text but not NUL-terminated). Multi-range tokens are copied into `buf`,
 * which must hold at least `bufsize` bytes and gets NUL-terminated. */
static const char   *
   _mulle_cpp_token_span( struct mulle_cpp_token *t,
                          char *buf, size_t bufsize,
                          size_t *np)
{
   size_t              n;
   struct mulle_cpp_lexer_range  *range;

   if( ! (t->flags & MULLE_CPP_TOKEN_EXTENDED) && t->ranges)
   {
      range = &t->ranges[ 0];
      *np   = (size_t) (range->end - range->start);
      return( range->start);
   }

   n = mulle_cpp_token_get_bytes( t, buf, bufsize - 1);
   buf[ n] = 0;
   *np     = n;
   return( buf);
}


/* Append the token's bytes to a buffer, without a fixed-size intermediate.
 * Returns the number of bytes appended. */
static size_t   _mulle_cpp_token_add_to_buffer( struct mulle_buffer *buffer,
                                                struct mulle_cpp_token *t)
{
   size_t                        i;
   size_t                        nranges;
   size_t                        total;
   size_t                        len;
   struct mulle_cpp_lexer_range  *range;

   nranges = mulle_cpp_token_get_nranges( t);
   total   = 0;
   for( i = 0; i < nranges; i++)
   {
      range = mulle_cpp_token_get_range( t, i);
      len   = (size_t) (range->end - range->start);
      mulle_buffer_add_bytes( buffer, range->start, len);
      total += len;
   }
   return( total);
}


static int   _mulle_cpp_token_text_is( struct mulle_cpp_token *t, const char *s)
{
   size_t                        i;
   size_t                        nranges;
   size_t                        len;
   size_t                        pos;
   struct mulle_cpp_lexer_range  *range;

   if( ! t)
      return( 0);

   len = strlen( s);
   if( len != mulle_cpp_token_get_length( t))
      return( 0);

   /* compare range by range instead of copying into a fixed scratch buffer,
    * so a continued identifier longer than the buffer still compares right */
   nranges = mulle_cpp_token_get_nranges( t);
   pos     = 0;
   for( i = 0; i < nranges; i++)
   {
      range = mulle_cpp_token_get_range( t, i);
      if( memcmp( range->start, &s[ pos],
                  (size_t) (range->end - range->start)))
         return( 0);
      pos += (size_t) (range->end - range->start);
   }
   return( 1);
}


static void   _mulle_cpp_skip_space( struct mulle_cpp_token **tokens, size_t n,
                                    size_t *pi)
{
   struct mulle_cpp_token   *t;

   while( *pi < n)
   {
      t = tokens[ *pi];
      if( mulle_cpp_token_is_space( t) ||
          t->code == mulle_cpp_lexer_eol_comment ||
          t->code == mulle_cpp_lexer_multiline_comment)
         (*pi)++;
      else
         break;
   }
}


/* 1 if nothing but whitespace (or a comment) is left between j and n */
static int   _mulle_cpp_at_end( struct mulle_cpp_token **tokens, size_t n,
                                size_t j)
{
   _mulle_cpp_skip_space( tokens, n, &j);
   return( j >= n);
}


/* The GLSL ES 1.00 predefined macros. C must not #undef the magic ones either
 * (C11 6.10.8.4), so the same set is rejected in both dialects, with a warning
 * in C and an error in GLSL. */
static int   _mulle_cpp_is_predefined_name( const char *name, size_t n)
{
   return( (n == 8 && (! memcmp( name, "__LINE__", 8) ||
                       ! memcmp( name, "__FILE__", 8))) ||
           (n == 11 && ! memcmp( name, "__VERSION__", 11)) ||
           (n == 5 && ! memcmp( name, "GL_ES", 5)));
}


static struct mulle_cpp_macro  *
   _mulle_cpp_parse_define( struct mulle_cpp *cpp,
                           struct mulle_cpp_token **tokens, size_t n,
                           size_t i, int persistent, int user_defined)
{
   struct mulle_cpp_macro   *macro;
   struct mulle_cpp_token   **body;
   char                     *variadic_name;
   size_t                   k;
   size_t                   nameindex;
   size_t                   nparams;

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n || ! mulle_cpp_token_is_identifier( tokens[ i]))
      return( NULL);

   macro = _mulle_cpp_alloc( cpp, sizeof( *macro), sizeof( void *));

   macro->name = _mulle_cpp_strdup_token( cpp, tokens[ i]);
   if( ! macro->name)
      return( NULL);
   macro->hash = _mulle_cpp_macro_hash( macro->name);

   /* GLSL ES 1.00 reserves macro names prefixed with "GL_" (its predefined
    * GL_ES is installed before any source is read, so user_defined is clear) */
   if( user_defined &&
       _mulle_cpp_dialect_is_glsl( &cpp->dialect) &&
       macro->name[ 0] == 'G' && macro->name[ 1] == 'L' && macro->name[ 2] == '_')
      _mulle_cpp_glsl_error( cpp, _mulle_cpp_current_line( cpp),
                             "macro names prefixed with 'GL_' are reserved in GLSL ES 1.00");

   i++;

   /* function-like only if '(' directly follows the name (no space) */
   if( i < n && _mulle_cpp_token_text_is( tokens[ i], "("))
   {
      int   ok;

      macro->is_function = 1;
      i++;
      ok            = 1;
      variadic_name = NULL;

      /* Parameter names are gathered in a pointerarray that lives on the
       * stack and grows into the heap only if needed; the name strings
       * themselves live in cpp->arena. */
      mulle_pointerarray_do_flexible( names, 8)
      {
         for( ;;)
         {
            _mulle_cpp_skip_space( tokens, n, &i);
            if( i >= n)
            {
               ok = 0;
               goto out;
            }

            if( _mulle_cpp_token_text_is( tokens[ i], ")"))
            {
               i++;
               break;
            }

            if( _mulle_cpp_token_is_code( tokens[ i], mulle_cpp_lexer_ellipsis) ||
                _mulle_cpp_token_text_is( tokens[ i], "..."))
            {
               macro->is_variadic = 1;
               i++;
               _mulle_cpp_skip_space( tokens, n, &i);
               if( i < n && _mulle_cpp_token_text_is( tokens[ i], ")"))
                  i++;
               break;
            }

            if( ! mulle_cpp_token_is_identifier( tokens[ i]))
            {
               ok = 0;
               goto out;
            }

            /* keep the identifier's index: _mulle_cpp_skip_space below also
             * skips a trailing comment, so tokens[ i - 1] would be that
             * comment (or a space), not the name */
            nameindex = i;
            i++;

            _mulle_cpp_skip_space( tokens, n, &i);
            if( i < n && _mulle_cpp_token_is_code( tokens[ i], mulle_cpp_lexer_ellipsis))
            {
               /* name... : variadic; the name becomes the variadic name */
               macro->is_variadic = 1;
               variadic_name      = _mulle_cpp_strdup_token( cpp, tokens[ nameindex]);
               if( ! variadic_name)
               {
                  ok = 0;
                  goto out;
               }
               i++;
               _mulle_cpp_skip_space( tokens, n, &i);
               if( i < n && _mulle_cpp_token_text_is( tokens[ i], ")"))
                  i++;
               break;
            }

            {
               char   *name;
               size_t j;
               int    dup;

               name = _mulle_cpp_strdup_token( cpp, tokens[ nameindex]);
               if( ! name)
               {
                  ok = 0;
                  goto out;
               }
               /* C11 6.10.3: the parameters of a function-like macro must be
                * distinct; GLSL ES 1.00 imports the C++ rule */
               dup = 0;
               for( j = 0; j < mulle_pointerarray_get_count( names); j++)
                  if( ! strcmp( (char *) mulle_pointerarray_get( names, j),
                                name))
                  {
                     dup = 1;
                     break;
                  }
               if( dup)
                  _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                                    "duplicate macro parameter name");
               mulle_pointerarray_add( names, name);
            }

            if( i < n && _mulle_cpp_token_is_code( tokens[ i], mulle_cpp_lexer_comma))
            {
               i++;
               continue;
            }
            if( i < n && _mulle_cpp_token_text_is( tokens[ i], ")"))
            {
               i++;
               break;
            }
            ok = 0;
            goto out;
         }

         /* copy the temporary name array into the arena */
         nparams = mulle_pointerarray_get_count( names);
         if( nparams)
         {
            size_t   j;

            macro->params = _mulle_cpp_alloc( cpp,
                                              nparams * sizeof( *macro->params),
                                              sizeof( void *));
            if( ! macro->params)
            {
               ok = 0;
               goto out;
            }
            for( j = 0; j < nparams; j++)
               macro->params[ j] = mulle_pointerarray_get( names, j);
         }
         macro->nparams       = nparams;
         macro->variadic_name = variadic_name;

      out:
         ;
      }

      if( ! ok)
         return( NULL);
   }

   if( macro->is_variadic)
      _mulle_cpp_glsl_error( cpp, _mulle_cpp_current_line( cpp),
                             "variadic macros are not supported in GLSL ES 1.00");

   _mulle_cpp_skip_space( tokens, n, &i);

   /* trim trailing whitespace */
   k = n;
   while( k > i && (mulle_cpp_token_is_space( tokens[ k - 1]) ||
                    tokens[ k - 1]->code == mulle_cpp_lexer_eol_comment ||
                    tokens[ k - 1]->code == mulle_cpp_lexer_multiline_comment))
      k--;

   body = (k > i) ? _mulle_cpp_alloc( cpp,
                                      (k - i) * sizeof( *body),
                                      sizeof( void *)) : NULL;
   macro->nbody = 0;
   while( i < k)
   {
      /* Translation phase 3 replaces a comment with one space, so a comment
       * can never be part of a replacement list (C11 6.10.3); store neither
       * the comment nor a placeholder. Leading and trailing ones are already
       * trimmed above, so this is the interior case: replaying it as an
       * unknown token on every expansion was the bug. */
      if( tokens[ i]->code == mulle_cpp_lexer_eol_comment ||
          tokens[ i]->code == mulle_cpp_lexer_multiline_comment)
      {
         i++;
         continue;
      }
      if( _mulle_cpp_dialect_is_glsl( &cpp->dialect) &&
          ! cpp->dialect.allow_hash_operators)
      {
         if( _mulle_cpp_token_text_is( tokens[ i], "##"))
            _mulle_cpp_glsl_error( cpp, _mulle_cpp_current_line( cpp),
                                   "the '##' macro operator is not supported in GLSL ES 1.00");
         else if( _mulle_cpp_token_text_is( tokens[ i], "#"))
            _mulle_cpp_glsl_error( cpp, _mulle_cpp_current_line( cpp),
                                   "the '#' macro operator is not supported in GLSL ES 1.00");
      }
      /* when the body was gathered straight into the persistent arena, the
       * tokens are already its own; otherwise deep-copy them there */
      if( persistent)
         body[ macro->nbody] = tokens[ i];
      else
         body[ macro->nbody] = _mulle_cpp_copy_token_arena( cpp, tokens[ i],
                                                            &cpp->arena);
      if( ! body[ macro->nbody])
         return( NULL);
      macro->nbody++;
      i++;
   }
   macro->body = body;

   _mulle_cpp_install_macro( cpp, macro);
   return( macro);
}


static int   _mulle_cpp_do_undef( struct mulle_cpp *cpp,
                                 struct mulle_cpp_token **tokens, size_t n,
                                 size_t i)
{
   unsigned int             idx;
   struct mulle_cpp_macro   *p;
   struct mulle_cpp_macro   **pp;
   struct mulle_buffer      namebuffer;
   char                     *name;
   size_t                   namelen;
   size_t                   line;

   line = _mulle_cpp_current_line( cpp);

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n || ! mulle_cpp_token_is_identifier( tokens[ i]))
   {
      _mulle_cpp_error( cpp, line, "macro names must be identifiers");
      return( mulle_cpp_ok);
   }

   mulle_buffer_init_default( &namebuffer);
   namelen = _mulle_cpp_token_add_to_buffer( &namebuffer, tokens[ i]);
   name    = mulle_buffer_get_string( &namebuffer);

   /* GLSL rejects undefining a predefined macro, C only diagnoses it */
   if( _mulle_cpp_is_predefined_name( name, namelen))
      _mulle_cpp_constraint( cpp, line, "undefining a predefined macro");

   ++i;
   if( ! _mulle_cpp_at_end( tokens, n, i))
      _mulle_cpp_constraint( cpp, line,
                             "extra tokens at end of '#undef' directive");

   if( ! cpp->macros)
   {
      mulle_buffer_done( &namebuffer);
      return( mulle_cpp_ok);
   }

   {
      unsigned int   hash;

      hash = _mulle_cpp_macro_hash( name);
      idx  = hash % cpp->macros_size;
      for( pp = &cpp->macros[ idx]; (p = *pp); pp = &p->next)
      {
         if( p->hash == hash && ! strcmp( p->name, name))
         {
            *pp = p->next;
            cpp->macros_count--;
            break;
         }
      }
   }
   mulle_buffer_done( &namebuffer);
   return( mulle_cpp_ok);
}


/*
 * Integer constant expression evaluator for #if / #elif.
 *
 * Supported: integer literals, identifiers (undefined -> 0, defined object
 * macros are expanded), defined X / defined(X), unary + - ! ~, binary
 * * / % + - << >> < <= > >= == != & ^ | && ||, ternary ?: and parentheses.
 */
struct mulle_cpp_expr
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_token     **tokens;
   size_t                     n;
   size_t                     i;
   int                        error;
   int                        depth;
   /* > 0 while parsing an operand that is not evaluated (the right side of
    * a short-circuited || / && or the branch a ?: did not take). GLSL only
    * reports undefined identifiers in evaluated operands, so the counter
    * gates that diagnostic. */
   int                        suppress;
   /* The wording of the failure, when clang names it specifically: a token
    * that can never start an operand, or one that cannot be a binary
    * operator. NULL means the generic #if error applies. */
   const char                 *diag;
   /* An object-like macro's replacement list is spliced into e->tokens in
    * place, so its parentheses can balance against tokens of the directive
    * line (C11 6.10.3.4). A name whose spliced region is still live at the
    * use site is not expanded again, which is how a self- or mutually
    * recursive object macro terminates. */
   struct
   {
      struct mulle_cpp_macro  *macro;
      size_t                  end;
   } hide[ 16];
   int                        nhide;
};

enum mulle_cpp_binary_op
{
   mulle_cpp_binary_none,
   mulle_cpp_binary_or_or,
   mulle_cpp_binary_and_and,
   mulle_cpp_binary_or,
   mulle_cpp_binary_xor,
   mulle_cpp_binary_and,
   mulle_cpp_binary_eq,
   mulle_cpp_binary_ne,
   mulle_cpp_binary_le,
   mulle_cpp_binary_ge,
   mulle_cpp_binary_lt,
   mulle_cpp_binary_gt,
   mulle_cpp_binary_shl,
   mulle_cpp_binary_shr,
   mulle_cpp_binary_add,
   mulle_cpp_binary_sub,
   mulle_cpp_binary_mul,
   mulle_cpp_binary_div,
   mulle_cpp_binary_mod
};

static long long   _mulle_cpp_expr_ternary( struct mulle_cpp_expr *e);

static void   _mulle_cpp_expr_skip( struct mulle_cpp_expr *e)
{
   while( e->i < e->n)
   {
      struct mulle_cpp_token   *t;

      t = e->tokens[ e->i];
      if( mulle_cpp_token_is_space( t) ||
          t->code == mulle_cpp_lexer_eol_comment ||
          t->code == mulle_cpp_lexer_multiline_comment)
         e->i++;
      else
         break;
   }
}


static struct mulle_cpp_token  *
   _mulle_cpp_expr_peek( struct mulle_cpp_expr *e)
{
   _mulle_cpp_expr_skip( e);
   if( e->i >= e->n)
      return( NULL);
   return( e->tokens[ e->i]);
}


static long long   _mulle_cpp_expr_number( struct mulle_cpp_token *t)
{
   char         buf[ 64];
   char         *end;
   const char   *p;
   size_t       i;
   size_t       n;
   long long    v;

   p = _mulle_cpp_token_span( t, buf, sizeof( buf), &n);
   /* a leading 0 means octal (or hex); strtoll has to interpret those */
   if( n && n < sizeof( buf) && (n == 1 || p[ 0] != '0'))
   {
      /* #if lines carry plain decimal literals: accumulate those directly
       * instead of paying for strtoll's prefix and suffix handling */
      v = 0;
      for( i = 0; i < n; i++)
      {
         if( (uint8_t) (p[ i] - '0') > 9)
            break;
         v = v * 10 + (p[ i] - '0');
      }
      if( i == n)
         return( v);

      /* hex, octal, suffixes: let strtoll have a terminated copy */
      if( p != buf)
      {
         memcpy( buf, p, n);
         p = buf;
      }
      buf[ n] = 0;
      return( strtoll( buf, &end, 0));
   }

   n = mulle_cpp_token_get_bytes( t, buf, sizeof( buf) - 1);
   buf[ n] = 0;
   v = strtoll( buf, &end, 0);
   return( v);
}


/*
 * A macro argument: a slice of the directive's own tokens. `#if` collects
 * arguments from the expression token array rather than from the source
 * stream, so a function-like macro can be expanded while a conditional is
 * being evaluated.
 */
struct mulle_cpp_arg
{
   struct mulle_cpp_token   **tokens;
   size_t                   n;
};


static struct mulle_cpp_arg   *_mulle_cpp_prescan_args( struct mulle_cpp *cpp,
                                                       struct mulle_cpp_macro *macro,
                                                       struct mulle_cpp_arg *args,
                                                       int nargs,
                                                       struct mulle_cpp_token *site);
static struct mulle_cpp_token **_mulle_cpp_substitute( struct mulle_cpp *cpp,
                                                      struct mulle_cpp_macro *macro,
                                                      struct mulle_cpp_arg *args,
                                                      int nargs,
                                                      size_t *outn);
static int   _mulle_cpp_evaluate_tokens_at( struct mulle_cpp *cpp,
                                            struct mulle_cpp_token **tokens,
                                            size_t n, int depth, int suppress,
                                            int *result, const char **diagp);


static size_t   _mulle_cpp_expr_nonspace( struct mulle_cpp_expr *e, size_t i)
{
   while( i < e->n && mulle_cpp_token_is_space( e->tokens[ i]))
      i++;
   return( i);
}


/* append tokens[ start, end ] as one argument, without surrounding space */
static void   _mulle_cpp_expr_add_arg( struct mulle_cpp_expr *e,
                                       struct mulle_cpp_arg **argsp,
                                       size_t *nargsp, size_t *capp,
                                       size_t start, size_t end)
{
   struct mulle_cpp_arg     *args;
   struct mulle_cpp_token   **tokens;
   size_t                   n;

   start = _mulle_cpp_expr_nonspace( e, start);
   while( end > start && mulle_cpp_token_is_space( e->tokens[ end - 1]))
      end--;

   n      = end - start;
   tokens = NULL;
   if( n)
   {
      tokens = _mulle_cpp_alloc_token_mem( e->cpp, n * sizeof( *tokens),
                                           sizeof( void *));
      memcpy( tokens, &e->tokens[ start], n * sizeof( *tokens));
   }

   if( *nargsp == *capp)
   {
      struct mulle_cpp_arg   *grown;
      size_t                 cap;

      cap   = *capp ? *capp * 2 : 4;
      grown = _mulle_cpp_alloc_token_mem( e->cpp, cap * sizeof( *grown),
                                          sizeof( void *));
      if( *nargsp)
         memcpy( grown, *argsp, *nargsp * sizeof( *grown));
      *argsp = grown;
      *capp  = cap;
   }

   args = *argsp;
   args[ *nargsp].tokens = tokens;
   args[ *nargsp].n      = n;
   (*nargsp)++;
}


/*
 * Collect the arguments of a function-like macro call from the expression
 * tokens. e->i points at the '('; on return it is past the matching ')'. A
 * comma inside nested parentheses does not split arguments.
 */
static int   _mulle_cpp_expr_args( struct mulle_cpp_expr *e,
                                   struct mulle_cpp_arg **argsp)
{
   struct mulle_cpp_token   *t;
   size_t                   i;
   size_t                   start;
   size_t                   depth;
   size_t                   nargs;
   size_t                   cap;

   *argsp = NULL;
   nargs  = 0;
   cap    = 0;
   depth  = 0;
   start  = e->i + 1;
   i      = start;

   for( ; i < e->n; i++)
   {
      t = e->tokens[ i];
      if( _mulle_cpp_token_text_is( t, "("))
      {
         depth++;
         continue;
      }
      if( _mulle_cpp_token_text_is( t, ")"))
      {
         if( depth)
         {
            depth--;
            continue;
         }
         _mulle_cpp_expr_add_arg( e, argsp, &nargs, &cap, start, i);
         e->i = i + 1;
         return( (int) nargs);
      }
      if( ! depth && _mulle_cpp_token_text_is( t, ","))
      {
         _mulle_cpp_expr_add_arg( e, argsp, &nargs, &cap, start, i);
         start = i + 1;
      }
   }
   return( -1);
}


/*
 * Expand one function-like macro call and evaluate the result. Conditionals
 * used to expand only object-like macros, so `#if __GNUC_PREREQ(2,8)` and
 * every other function-like condition read as 0: real headers then took their
 * fallback branch and glibc's __THROW/__nonnull vanished from the output.
 */
static int   _mulle_cpp_expr_call( struct mulle_cpp_expr *e,
                                   struct mulle_cpp_macro *macro,
                                   struct mulle_cpp_token *site,
                                   long long *value)
{
   struct mulle_cpp_arg     *args;
   struct mulle_cpp_token   **out;
   size_t                   outn;
   int                      nargs;
   int                      result;
   int                      ok;

   if( macro->expanding || e->depth >= 16)
      return( 0);

   nargs = _mulle_cpp_expr_args( e, &args);
   if( nargs < 0)
      return( 0);

   /* "F()" with a parameter is a single empty argument, not zero args */
   if( nargs == 0 && macro->nparams > 0)
   {
      args = _mulle_cpp_alloc_token_mem( e->cpp, sizeof( *args),
                                         sizeof( void *));
      args[ 0].tokens = NULL;
      args[ 0].n      = 0;
      nargs           = 1;
   }

   if( nargs < (int) macro->nparams && ! macro->is_variadic)
      return( 0);

   args = _mulle_cpp_prescan_args( e->cpp, macro, args, nargs, site);
   out  = _mulle_cpp_substitute( e->cpp, macro, args, nargs, &outn);
   if( outn == (size_t) -1)
      return( 0);

   macro->expanding = 1;
   ok = _mulle_cpp_evaluate_tokens_at( e->cpp, out, outn, e->depth + 1,
                                       e->suppress, &result, NULL);
   macro->expanding = 0;

   if( ! ok)
      return( 0);

   *value = result;
   return( 1);
}


/*
 * Names gcc and clang treat as predefined *operators*, not macros. They answer
 * 1 in `#ifdef` and in `defined()`, which is how real headers ask whether the
 * operator exists at all.
 */
static int   _mulle_cpp_operator_name( const char *p, size_t n)
{
   return( (n == sizeof( "__has_include") - 1 &&
            ! memcmp( p, "__has_include", n)) ||
           (n == sizeof( "__has_include_next") - 1 &&
            ! memcmp( p, "__has_include_next", n)) ||
           (n == sizeof( "__has_attribute") - 1 &&
            ! memcmp( p, "__has_attribute", n)) ||
           (n == sizeof( "__has_builtin") - 1 &&
            ! memcmp( p, "__has_builtin", n)) ||
           (n == sizeof( "__has_c_attribute") - 1 &&
            ! memcmp( p, "__has_c_attribute", n)) ||
           (n == sizeof( "__has_feature") - 1 &&
            ! memcmp( p, "__has_feature", n)) ||
           (n == sizeof( "__has_extension") - 1 &&
            ! memcmp( p, "__has_extension", n)) ||
           (n == sizeof( "__building_module") - 1 &&
            ! memcmp( p, "__building_module", n)));
}


/*
 * __has_attribute( <name> ) / __has_builtin( <name> ): a preprocessor can not
 * ask a compiler which attributes or builtins it knows, but the answer only
 * selects source text - attributes are passed through, never applied. Claiming
 * support keeps a glibc header's __THROW/__nonnull intact; answering 0 made
 * every one of them expand to nothing.
 */
static int   _mulle_cpp_has_keyword( struct mulle_cpp_expr *e)
{
   struct mulle_cpp_token   *t;
   int                      depth;
   int                      seen;

   t = _mulle_cpp_expr_peek( e);
   if( ! t || ! _mulle_cpp_token_text_is( t, "("))
      return( 0);
   e->i++;

   depth = 1;
   seen  = 0;
   for( ;;)
   {
      t = _mulle_cpp_expr_peek( e);
      if( ! t)
         return( 0);
      if( _mulle_cpp_token_text_is( t, "("))
         depth++;
      else if( _mulle_cpp_token_text_is( t, ")"))
      {
         if( --depth == 0)
         {
            e->i++;
            break;
         }
      }
      else if( mulle_cpp_token_is_identifier( t))
         seen = 1;
      e->i++;
   }
   return( seen);
}


/*
 * __has_include( <name> ) / __has_include( "name" ): ask the include callback
 * whether the header resolves, without pushing it. GCC and clang expose this
 * as a builtin operator and real headers gate code on it, so a preprocessor
 * that answers 0 for everything loses whole blocks. __has_include_next is
 * accepted as an alias; the callback decides where the search starts.
 */
static int   _mulle_cpp_has_include( struct mulle_cpp_expr *e, int is_next)
{
   struct mulle_cpp         *cpp;
   struct mulle_cpp_token   *t;
   const void               *bytes;
   const char               *resolved;
   const char               *resolved_path;
   struct mulle_buffer      namebuffer;
   char                     *name;
   size_t                   namelen;
   size_t                   len;
   int                      system;
   int                      rval;

   cpp = e->cpp;
   if( ! cpp->callbacks.include)
      return( 0);

   t = _mulle_cpp_expr_peek( e);
   if( ! t || ! _mulle_cpp_token_text_is( t, "("))
      return( 0);
   e->i++;

   t = _mulle_cpp_expr_peek( e);
   if( ! t)
      return( 0);

   mulle_buffer_init_default( &namebuffer);
   system = 0;

   if( t->kind == mulle_cpp_token_string ||
       t->code == mulle_cpp_lexer_lozenge_string)
   {
      char   *full;
      char   quote;

      _mulle_cpp_token_add_to_buffer( &namebuffer, t);
      len   = mulle_buffer_get_length( &namebuffer);
      full  = mulle_buffer_get_string( &namebuffer);
      quote = full[ 0];
      if( (quote != '"' && quote != '<') || len < 2)
         goto fail;
      system = (quote == '<');
      /* strip the delimiting quote / angle brackets */
      memmove( full, full + 1, len - 2);
      full[ len - 2] = 0;
      mulle_buffer_set_length( &namebuffer, len - 2,
                               MULLE_BUFFER_NO_SHRINK_OR_ZEROFILL);
      e->i++;
   }
   else if( _mulle_cpp_token_text_is( t, "<"))
   {
      system = 1;
      e->i++;
      for( ;;)
      {
         t = _mulle_cpp_expr_peek( e);
         if( ! t)
            goto fail;
         if( _mulle_cpp_token_text_is( t, ">"))
         {
            e->i++;
            break;
         }
         _mulle_cpp_token_add_to_buffer( &namebuffer, t);
         e->i++;
      }
   }
   else
      goto fail;

   t = _mulle_cpp_expr_peek( e);
   if( ! t || ! _mulle_cpp_token_text_is( t, ")"))
      goto fail;
   e->i++;

   namelen = mulle_buffer_get_length( &namebuffer);
   if( ! namelen)
      goto fail;

   name          = mulle_buffer_get_string( &namebuffer);
   bytes         = NULL;
   resolved      = name;
   resolved_path = NULL;
   /* depth 0 marks a probe: no source is pushed, so -H stays quiet. The
    * callback still reads what it is asked about, since being readable is
    * what the probe answers. */
   cpp->include_kind = is_next ? mulle_cpp_include_next
                               : mulle_cpp_include_normal;
   rval = (*cpp->callbacks.include)( cpp->callbacks.baton, name, system,
                                     is_next, 0,
                                     cpp->source ? cpp->source->path : NULL,
                                     &bytes, &len, &resolved,
                                     &resolved_path);
   cpp->include_kind = mulle_cpp_include_normal;
   mulle_buffer_done( &namebuffer);
   return( rval);

fail:
   mulle_buffer_done( &namebuffer);
   return( 0);
}


/*
 * Replace the single token at `at` (an object-like macro name) with its
 * replacement list `tokens[ 0, n )`. e->tokens grows; the tokens after the
 * name keep their relative order. Live hide regions after the splice point
 * shift right so they still name the same replacement list.
 */
static int   _mulle_cpp_expr_splice( struct mulle_cpp_expr *e, size_t at,
                                     struct mulle_cpp_token **tokens, size_t n)
{
   struct mulle_cpp_token   **grown;
   size_t                   tail;
   size_t                   total;
   int                      h;

   tail  = e->n - (at + 1);
   total = at + n + tail;

   grown = _mulle_cpp_alloc_token_mem( e->cpp, total * sizeof( *grown),
                                       sizeof( void *));
   if( ! grown)
      return( 0);

   if( at)
      memcpy( grown, e->tokens, at * sizeof( *grown));
   if( n)
      memcpy( &grown[ at], tokens, n * sizeof( *grown));
   if( tail)
      memcpy( &grown[ at + n], &e->tokens[ at + 1], tail * sizeof( *grown));

   e->tokens = grown;
   e->n      = total;

   for( h = 0; h < e->nhide; h++)
      if( e->hide[ h].end > at)
         e->hide[ h].end += n - 1;

   return( 1);
}


static long long   _mulle_cpp_expr_primary( struct mulle_cpp_expr *e)
{
   struct mulle_cpp_token   *t;
   char                     buf[ 256];
   size_t                   n;

   /* drop hide entries whose spliced region the parser has moved past */
   {
      int   src;
      int   dst;

      for( src = dst = 0; src < e->nhide; src++)
         if( e->hide[ src].end > e->i)
            e->hide[ dst++] = e->hide[ src];
      e->nhide = dst;
   }

   t = _mulle_cpp_expr_peek( e);
   if( ! t)
   {
      e->error = 1;
      return( 0);
   }

   if( _mulle_cpp_token_text_is( t, "("))
   {
      long long   v;
      e->i++;
      v = _mulle_cpp_expr_ternary( e);
      t = _mulle_cpp_expr_peek( e);
      if( ! t || ! _mulle_cpp_token_text_is( t, ")"))
      {
         e->error = 1;
         return( 0);
      }
      e->i++;
      return( v);
   }

   if( t->kind == mulle_cpp_token_number)
   {
      /* GLSL ES 1.00 wants an integer constant expression: `#if 1.0` is a
       * syntax error, even though the literal starts with an integer */
      if( _mulle_cpp_dialect_is_glsl( &e->cpp->dialect))
      {
         const char   *p;
         size_t       k;
         int          is_hex;

         p      = _mulle_cpp_token_span( t, buf, sizeof( buf), &n);
         is_hex = n > 1 && p[ 0] == '0' && (p[ 1] == 'x' || p[ 1] == 'X');
         for( k = 0; k < n; k++)
            if( p[ k] == '.' ||
                (! is_hex && (p[ k] == 'e' || p[ k] == 'E')))
            {
               e->i++;
               e->error = 1;
               return( 0);
            }
      }
      e->i++;
      return( _mulle_cpp_expr_number( t));
   }

   if( t->kind == mulle_cpp_token_characters)
   {
      char   c;
      e->i++;
      c = 0;
      n = mulle_cpp_token_get_bytes( t, buf, sizeof( buf) - 1);
      if( n >= 3)
         c = buf[ 1];
      return( (long long) (unsigned char) c);
   }

   if( mulle_cpp_token_is_identifier( t))
   {
      const char               *p;
      struct mulle_cpp_macro   *macro;

      /* stay in the source text: no copy, and the macro lookup gets the
       * length and hash instead of recomputing the hash from a C string */
      p = _mulle_cpp_token_span( t, buf, sizeof( buf), &n);
      e->i++;

      /* `#if __COUNTER__` consumes a number just like a use in source */
      if( n == sizeof( "__COUNTER__") - 1 &&
          ! memcmp( p, "__COUNTER__", n))
         return( (long long) e->cpp->counter++);

      if( n == sizeof( "__has_include") - 1 &&
          ! memcmp( p, "__has_include", n))
         return( _mulle_cpp_has_include( e, 0));

      if( n == sizeof( "__has_include_next") - 1 &&
          ! memcmp( p, "__has_include_next", n))
         return( _mulle_cpp_has_include( e, 1));

      /* nothing is ever built as a clang module here, so the argument is
       * consumed and the answer is 0, as in a non-modular clang build */
      if( n == sizeof( "__building_module") - 1 &&
          ! memcmp( p, "__building_module", n))
      {
         _mulle_cpp_has_keyword( e);
         return( 0);
      }

      /*
       * `__has_feature` and `__has_extension` ask about *this* compiler's
       * build, and it is a plain C/ObjC compiler: no sanitizers, no ARC, no
       * blocks. Answering 1 for every name made a header pick the pthread
       * thread backend because it saw `__has_feature(thread_sanitizer)`, while
       * the host compiler compiled that same text with C11 threads. The
       * argument is still consumed.
       */
      if( (n == sizeof( "__has_feature") - 1 &&
           ! memcmp( p, "__has_feature", n)) ||
          (n == sizeof( "__has_extension") - 1 &&
           ! memcmp( p, "__has_extension", n)))
      {
         _mulle_cpp_has_keyword( e);
         return( 0);
      }

      /* every other __has_* operator takes one identifier argument */
      if( _mulle_cpp_operator_name( p, n))
         return( _mulle_cpp_has_keyword( e));

      if( n == 7 && ! memcmp( p, "defined", 7))
      {
         int   paren;
         int   isdef;

         t     = _mulle_cpp_expr_peek( e);
         paren = (t && _mulle_cpp_token_text_is( t, "("));
         if( paren)
            e->i++;
         t = _mulle_cpp_expr_peek( e);
         if( ! t || ! mulle_cpp_token_is_identifier( t))
         {
            e->error = 1;
            return( 0);
         }
         p     = _mulle_cpp_token_span( t, buf, sizeof( buf), &n);
         e->i++;
         /* operator names count as predefined for `defined`, exactly as in
          * gcc and clang */
         isdef = _mulle_cpp_operator_name( p, n) ||
                 _mulle_cpp_find_macro_hash_len( e->cpp, p, n,
                                                 _mulle_cpp_macro_hash_len( p, n)) != NULL;
         if( paren)
         {
            t = _mulle_cpp_expr_peek( e);
            if( ! t || ! _mulle_cpp_token_text_is( t, ")"))
            {
               e->error = 1;
               return( 0);
            }
            e->i++;
         }
         return( isdef);
      }

      /* function-like macro invocation inside a conditional */
      macro = _mulle_cpp_find_macro_hash_len( e->cpp, p, n,
                                              _mulle_cpp_macro_hash_len( p, n));
      if( macro && macro->is_function)
      {
         size_t   k;

         k = _mulle_cpp_expr_nonspace( e, e->i);
         if( k < e->n && _mulle_cpp_token_text_is( e->tokens[ k], "("))
         {
            long long   v;

            e->i = k;
            if( _mulle_cpp_expr_call( e, macro, t, &v))
               return( v);
            return( 0);
         }
      }

      /* A defined object macro is expanded by splicing its replacement list
       * into the token stream, not by evaluating the body on its own: an
       * unbalanced list is legal, and its parentheses may be balanced by
       * tokens that follow the name on the directive line (C11 6.10.3.4). */
      if( macro && ! macro->is_function && macro->nbody)
      {
         size_t   at;
         int      h;
         int      hidden;

         at     = e->i - 1;
         hidden = 0;
         for( h = 0; h < e->nhide; h++)
            if( e->hide[ h].macro == macro && e->hide[ h].end > at)
            {
               hidden = 1;
               break;
            }

         if( ! hidden && e->nhide < 16 &&
             _mulle_cpp_expr_splice( e, at, macro->body, macro->nbody))
         {
            e->hide[ e->nhide].macro = macro;
            e->hide[ e->nhide].end   = at + macro->nbody;
            e->nhide++;
            e->i = at;
            return( _mulle_cpp_expr_primary( e));
         }
      }

      /* GLSL ES 1.00 section 3.4: an identifier not consumed by `defined`
       * and not naming a macro (the predefined ones are macros or magic)
       * is an error. C11 6.10.1 instead substitutes 0. An operand that is
       * not evaluated is exempt, which is why e->suppress gates this. */
      if( ! macro &&
          ! e->suppress &&
          _mulle_cpp_dialect_is_glsl( &e->cpp->dialect) &&
          ! _mulle_cpp_is_predefined_name( p, n))
         _mulle_cpp_glsl_error( e->cpp, _mulle_cpp_current_line( e->cpp),
                                "use of an undefined identifier in a conditional");
      return( 0);
   }

   /* Every operand form is handled above, so what is left is a token clang
    * names specifically: a string literal, '[', '?', ',' and the like can
    * never start a preprocessor expression. A ')' is the missing-value case
    * and keeps the generic wording. */
   if( ! e->diag && ! _mulle_cpp_token_text_is( t, ")"))
      e->diag = "invalid token at start of a preprocessor expression";
   e->error = 1;
   return( 0);
}


static long long   _mulle_cpp_expr_unary( struct mulle_cpp_expr *e)
{
   struct mulle_cpp_token   *t;
   const char               *p;
   char                     buf[ 4];
   size_t                   n;

   t = _mulle_cpp_expr_peek( e);
   if( ! t)
   {
      e->error = 1;
      return( 0);
   }

   /* every unary operator is one character: look at it once instead of
    * comparing the token text four times */
   p = _mulle_cpp_token_span( t, buf, sizeof( buf), &n);
   if( n == 1)
   {
      switch( p[ 0])
      {
      case '!' : e->i++; return( ! _mulle_cpp_expr_unary( e));
      case '~' : e->i++; return( ~ _mulle_cpp_expr_unary( e));
      case '-' : e->i++; return( - _mulle_cpp_expr_unary( e));
      case '+' : e->i++; return( _mulle_cpp_expr_unary( e));
      }
   }
   return( _mulle_cpp_expr_primary( e));
}


/* Precedence by operator, higher binding tighter (C rules). */
static const uint8_t   mulle_cpp_binary_prec[] =
{
   [mulle_cpp_binary_or_or]   = 1,
   [mulle_cpp_binary_and_and] = 2,
   [mulle_cpp_binary_or]      = 3,
   [mulle_cpp_binary_xor]     = 4,
   [mulle_cpp_binary_and]     = 5,
   [mulle_cpp_binary_eq]      = 6,
   [mulle_cpp_binary_ne]      = 6,
   [mulle_cpp_binary_le]      = 7,
   [mulle_cpp_binary_ge]      = 7,
   [mulle_cpp_binary_lt]      = 7,
   [mulle_cpp_binary_gt]      = 7,
   [mulle_cpp_binary_shl]     = 8,
   [mulle_cpp_binary_shr]     = 8,
   [mulle_cpp_binary_add]     = 9,
   [mulle_cpp_binary_sub]     = 9,
   [mulle_cpp_binary_mul]     = 10,
   [mulle_cpp_binary_div]     = 10,
   [mulle_cpp_binary_mod]     = 10
};


/* returns the operator at the current token, advancing past it, or
 * mulle_cpp_binary_none if the token is not a binary operator. Sets *prec.
 * Every operator is one or two characters, so looking at the text settles
 * it; the old table walked up to 18 entries with a text compare each. */
static int   _mulle_cpp_expr_binary_op( struct mulle_cpp_expr *e, int *prec)
{
   struct mulle_cpp_token   *t;
   const char               *p;
   char                     buf[ 4];
   size_t                   n;
   int                      op;

   t = _mulle_cpp_expr_peek( e);
   if( ! t)
      return( mulle_cpp_binary_none);

   p  = _mulle_cpp_token_span( t, buf, sizeof( buf), &n);
   op = mulle_cpp_binary_none;

   switch( n)
   {
   case 1 :
      switch( p[ 0])
      {
      case '|' : op = mulle_cpp_binary_or;  break;
      case '^' : op = mulle_cpp_binary_xor; break;
      case '&' : op = mulle_cpp_binary_and; break;
      case '<' : op = mulle_cpp_binary_lt;  break;
      case '>' : op = mulle_cpp_binary_gt;  break;
      case '+' : op = mulle_cpp_binary_add; break;
      case '-' : op = mulle_cpp_binary_sub; break;
      case '*' : op = mulle_cpp_binary_mul; break;
      case '/' : op = mulle_cpp_binary_div; break;
      case '%' : op = mulle_cpp_binary_mod; break;
      }
      break;

   case 2 :
      switch( ((unsigned int) (unsigned char) p[ 0] << 8) |
              (unsigned int) (unsigned char) p[ 1])
      {
      case (('|' << 8) | '|') : op = mulle_cpp_binary_or_or;   break;
      case (('&' << 8) | '&') : op = mulle_cpp_binary_and_and; break;
      case (('=' << 8) | '=') : op = mulle_cpp_binary_eq;      break;
      case (('!' << 8) | '=') : op = mulle_cpp_binary_ne;      break;
      case (('<' << 8) | '=') : op = mulle_cpp_binary_le;      break;
      case (('>' << 8) | '=') : op = mulle_cpp_binary_ge;      break;
      case (('<' << 8) | '<') : op = mulle_cpp_binary_shl;     break;
      case (('>' << 8) | '>') : op = mulle_cpp_binary_shr;     break;
      }
      break;
   }

   if( op == mulle_cpp_binary_none)
   {
      /* A token where a binary operator belongs, and not one that ends an
       * operand: clang names this instead of the generic #if error. ')' ,
       * ',' and ':' close a subexpression, and '?' is the conditional that
       * the ternary parser consumes next. */
      if( ! e->diag &&
          ! _mulle_cpp_token_text_is( t, ")") &&
          ! _mulle_cpp_token_text_is( t, ",") &&
          ! _mulle_cpp_token_text_is( t, ":") &&
          ! _mulle_cpp_token_text_is( t, "?"))
         e->diag = "token is not a valid binary operator in a preprocessor subexpression";
      return( op);
   }

   *prec = mulle_cpp_binary_prec[ op];
   e->i++;
   return( op);
}


static long long   _mulle_cpp_expr_binary( struct mulle_cpp_expr *e,
                                          int minprec)
{
   long long   lhs;
   long long   rhs;
   int         op;
   int         prec;

   lhs = _mulle_cpp_expr_unary( e);

   for( ;;)
   {
      prec = 0;
      op   = _mulle_cpp_expr_binary_op( e, &prec);
      if( op == mulle_cpp_binary_none || prec < minprec)
      {
         /* put back the operator token we peeked (did not consume on
          * none; on low precedence the caller still needs it) */
         if( op != mulle_cpp_binary_none)
            e->i--;
         break;
      }

      if( op == mulle_cpp_binary_or_or && lhs)
      {
         /* the right operand is not evaluated: undefined identifiers in it
          * must stay silent (GLSL ES 1.00 section 3.4) */
         e->suppress++;
         rhs = _mulle_cpp_expr_binary( e, prec + 1);
         e->suppress--;
         lhs = 1;
      }
      else if( op == mulle_cpp_binary_and_and && ! lhs)
      {
         e->suppress++;
         rhs = _mulle_cpp_expr_binary( e, prec + 1);
         e->suppress--;
         lhs = 0;
      }
      else
      {
         rhs = _mulle_cpp_expr_binary( e, prec + 1);

         switch( op)
         {
         case mulle_cpp_binary_or_or:   lhs = lhs || rhs; break;
         case mulle_cpp_binary_and_and: lhs = lhs && rhs; break;
         case mulle_cpp_binary_or:      lhs = lhs | rhs;  break;
         case mulle_cpp_binary_xor:     lhs = lhs ^ rhs;  break;
         case mulle_cpp_binary_and:     lhs = lhs & rhs;  break;
         case mulle_cpp_binary_eq:      lhs = lhs == rhs; break;
         case mulle_cpp_binary_ne:      lhs = lhs != rhs; break;
         case mulle_cpp_binary_le:      lhs = lhs <= rhs; break;
         case mulle_cpp_binary_ge:      lhs = lhs >= rhs; break;
         case mulle_cpp_binary_lt:      lhs = lhs < rhs;  break;
         case mulle_cpp_binary_gt:      lhs = lhs > rhs;  break;
         case mulle_cpp_binary_shl:     lhs = lhs << rhs; break;
         case mulle_cpp_binary_shr:     lhs = lhs >> rhs; break;
         case mulle_cpp_binary_add:     lhs = lhs + rhs;  break;
         case mulle_cpp_binary_sub:     lhs = lhs - rhs;  break;
         case mulle_cpp_binary_mul:     lhs = lhs * rhs;  break;
         case mulle_cpp_binary_div:     lhs = rhs ? lhs / rhs : 0; break;
         case mulle_cpp_binary_mod:     lhs = rhs ? lhs % rhs : 0; break;
         default:                       break;
         }
      }
   }
   return( lhs);
}


static long long   _mulle_cpp_expr_ternary( struct mulle_cpp_expr *e)
{
   long long                cond;
   long long                a;
   long long                b;
   struct mulle_cpp_token   *t;

   cond = _mulle_cpp_expr_binary( e, 1);

   t = _mulle_cpp_expr_peek( e);
   if( t && _mulle_cpp_token_text_is( t, "?"))
   {
      e->i++;
      /* only the branch that is taken is evaluated: the other one may
       * mention undefined identifiers without an error (GLSL ES 1.00) */
      if( cond)
      {
         a = _mulle_cpp_expr_ternary( e);
         t = _mulle_cpp_expr_peek( e);
         if( ! t || ! _mulle_cpp_token_text_is( t, ":"))
         {
            e->error = 1;
            return( 0);
         }
         e->i++;
         e->suppress++;
         b = _mulle_cpp_expr_ternary( e);
         e->suppress--;
      }
      else
      {
         e->suppress++;
         a = _mulle_cpp_expr_ternary( e);
         e->suppress--;
         t = _mulle_cpp_expr_peek( e);
         if( ! t || ! _mulle_cpp_token_text_is( t, ":"))
         {
            e->error = 1;
            return( 0);
         }
         e->i++;
         b = _mulle_cpp_expr_ternary( e);
      }
      return( cond ? a : b);
   }
   return( cond);
}


static int   _mulle_cpp_evaluate_tokens_at( struct mulle_cpp *cpp,
                                            struct mulle_cpp_token **tokens,
                                            size_t n, int depth, int suppress,
                                            int *result, const char **diagp)
{
   struct mulle_cpp_expr   e;
   long long               value;
   struct mulle_cpp_token  *t;

   memset( &e, 0, sizeof( e));
   e.cpp      = cpp;
   e.tokens   = tokens;
   e.n        = n;
   e.depth    = depth;
   e.suppress = suppress;

   value = _mulle_cpp_expr_ternary( &e);

   _mulle_cpp_expr_skip( &e);
   t = (e.i < e.n) ? e.tokens[ e.i] : NULL;
   if( e.error || t)
   {
      if( diagp)
      {
         *diagp = e.diag;
         /* A whole expression parsed and a token is left over: it holds a
          * place no binary operator can, which clang names specifically.
          * ')' and ',' end an operand list rather than an operator and keep
          * the generic wording, as does any failure inside the parse. */
         if( ! *diagp && ! e.error && t &&
             ! _mulle_cpp_token_text_is( t, ")") &&
             ! _mulle_cpp_token_text_is( t, ","))
            *diagp = "token is not a valid binary operator in a preprocessor subexpression";
      }
      return( 0);
   }

   *result = (int) value;
   return( 1);
}


static int   _mulle_cpp_evaluate_tokens( struct mulle_cpp *cpp,
                                        struct mulle_cpp_token **tokens,
                                        size_t n, int *result,
                                        const char **diagp)
{
   return( _mulle_cpp_evaluate_tokens_at( cpp, tokens, n, 0, 0, result,
                                          diagp));
}



static int   _mulle_cpp_name_seen( struct mulle_cpp *cpp, const char *name)
{
   struct mulle_cpp_name   *p;

   for( p = cpp->imported; p; p = p->next)
      if( ! strcmp( p->name, name))
         return( 1);
   return( 0);
}


static void   _mulle_cpp_mark_name( struct mulle_cpp *cpp, const char *name)
{
   struct mulle_cpp_name   *p;
   size_t                  len;

   if( _mulle_cpp_name_seen( cpp, name))
      return;

   p       = _mulle_cpp_alloc( cpp, sizeof( *p), sizeof( void *));
   len     = strlen( name);
   p->name = _mulle_cpp_strdup( cpp, name, len);
   p->next = cpp->imported;
   cpp->imported = p;
}


static const char   *_mulle_cpp_guard_for_path( struct mulle_cpp *cpp,
                                                const char *path)
{
   struct mulle_cpp_guard   *g;

   for( g = cpp->guards; g; g = g->next)
      if( ! strcmp( g->path, path))
         return( g->name);
   return( NULL);
}


static void   _mulle_cpp_add_guard( struct mulle_cpp *cpp,
                                    const char *path, const char *name)
{
   struct mulle_cpp_guard   *g;

   if( _mulle_cpp_guard_for_path( cpp, path))
      return;

   g       = _mulle_cpp_alloc( cpp, sizeof( *g), sizeof( void *));
   g->path = _mulle_cpp_strdup( cpp, path, strlen( path));
   g->name = _mulle_cpp_strdup( cpp, name, strlen( name));
   g->next = cpp->guards;
   cpp->guards = g;
}


/* gcc and clang do not rescan a header whose wrapper macro is defined. A
 * guarded glibc header gets re-included dozens of times per run (stdint.h 88
 * times for mulle-core.h) and without this every one of those re-lexes the
 * whole file only to throw it away in the #ifndef. */
static int   _mulle_cpp_guard_skips( struct mulle_cpp *cpp, const char *path)
{
   const char   *name;

   if( ! path)
      return( 0);
   name = _mulle_cpp_guard_for_path( cpp, path);
   return( name && mulle_cpp_find_macro( cpp, name) != NULL);
}


/* a token outside the wrapper means this is not a pure wrapper header */
static void   _mulle_cpp_poison_wrapper( struct mulle_cpp *cpp)
{
   if( cpp->source && ! (cpp->source->wrapper_state & 0x1))
      cpp->source->wrapper_state = mulle_cpp_wrapper_poisoned;
}


static void   _mulle_cpp_include_missing( struct mulle_cpp *cpp,
                                          const char *name, uintptr_t line)
{
   char     msg[ 1024 + 32];
   size_t   msg_len;

   msg_len = strlen( name);
   memcpy( msg, name, msg_len);
   memcpy( &msg[ msg_len], ": No such file or directory",
           sizeof( ": No such file or directory"));
   _mulle_cpp_diagnostic( cpp, mulle_cpp_get_source_name( cpp), line, 0, 2,
                          msg);
}


static struct mulle_cpp_token  **
   _mulle_cpp_prescan( struct mulle_cpp *cpp,
                      struct mulle_cpp_token **tokens, size_t n,
                      struct mulle_cpp_token *site, size_t *outn);


/* The directive word, for the diagnostic when the operand is not a name */
static const char   *_mulle_cpp_include_expects( enum mulle_cpp_include_kind type)
{
   switch( type)
   {
   case mulle_cpp_include_import :
      return( "#import expects \"FILENAME\" or <FILENAME>");

   case mulle_cpp_include_next :
      return( "#include_next expects \"FILENAME\" or <FILENAME>");

   default :
      return( "#include expects \"FILENAME\" or <FILENAME>");
   }
}


static void   _mulle_cpp_do_include( struct mulle_cpp *cpp,
                                    struct mulle_cpp_token **tokens,
                                    size_t n, size_t i,
                                    enum mulle_cpp_include_kind type)
{
   struct mulle_cpp_token   *t;
   struct mulle_cpp_token   **expanded;
   const void               *bytes;
   const char               *resolved;
   const char               *resolved_path;
   const char               *key;
   struct mulle_buffer      namebuffer;
   char                     *name;
   size_t                   len;
   size_t                   namelen;
   size_t                   nexpanded;
   size_t                   line;
   int                      system;
   int                      depth;
   int                      rval;
   enum mulle_cpp_include_kind  saved_kind;

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n)
   {
      _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                        _mulle_cpp_include_expects( type));
      return;
   }

   t      = tokens[ i];
   line   = t->line;
   system = 0;
   bytes  = NULL;

   mulle_buffer_init_default( &namebuffer);

   /*
    * C11 6.10.2p4: the tokens after the directive are macro replaced before
    * the header name is recognized, so `#include HEADER` works when HEADER
    * expands to "a.h" or to <a.h>. Only the two literal spellings were
    * matched before, and a macro operand fell through to `done` as if the
    * directive were not there at all.
    */
   if( t->kind != mulle_cpp_token_string &&
       t->code != mulle_cpp_lexer_lozenge_string &&
       ! _mulle_cpp_token_text_is( t, "<"))
   {
      expanded = _mulle_cpp_prescan( cpp, tokens + i, n - i, t, &nexpanded);
      tokens   = expanded;
      n        = nexpanded;
      i        = 0;
      _mulle_cpp_skip_space( tokens, n, &i);
      t        = i < n ? tokens[ i] : NULL;
   }

   if( t && (t->kind == mulle_cpp_token_string ||
             t->code == mulle_cpp_lexer_lozenge_string))
   {
      char   *full;
      char   quote;

      _mulle_cpp_token_add_to_buffer( &namebuffer, t);
      len   = mulle_buffer_get_length( &namebuffer);
      full  = mulle_buffer_get_string( &namebuffer);
      quote = full[ 0];
      if( (quote == '"' || quote == '<') && len >= 2)
      {
         system = (quote == '<');
         /* strip the delimiting quote / angle brackets */
         memmove( full, full + 1, len - 2);
         full[ len - 2] = 0;
         mulle_buffer_set_length( &namebuffer, len - 2,
                                  MULLE_BUFFER_NO_SHRINK_OR_ZEROFILL);
      }
   }
   else if( t && _mulle_cpp_token_text_is( t, "<"))
   {
      system = 1;
      i++;
      while( i < n && ! _mulle_cpp_token_text_is( tokens[ i], ">"))
      {
         _mulle_cpp_token_add_to_buffer( &namebuffer, tokens[ i]);
         i++;
      }
   }
   else
   {
      /* an operand that is neither a string nor <...>: the macro did not
       * expand to a header name, or there was no macro to expand */
      _mulle_cpp_error( cpp, line, _mulle_cpp_include_expects( type));
      goto done;
   }

   namelen = mulle_buffer_get_length( &namebuffer);
   if( ! namelen)
      goto done;
   name = mulle_buffer_get_string( &namebuffer);

   /* A header that includes itself, or an include cycle, has no guard to
    * stop it. Without a cap this recursed until the allocator was exhausted
    * and the process aborted. gcc stops at 200 as well. */
   {
      struct mulle_cpp_source   *source;

      depth = 0;
      for( source = cpp->source; source; source = source->next)
         depth++;

      if( depth >= 200)
      {
         _mulle_cpp_diagnostic( cpp, mulle_cpp_get_source_name( cpp),
                               line, 0, 2,
                               "include nested too deeply");
         goto done;
      }
   }

   if( ! cpp->callbacks.include)
      goto done;

   resolved      = name;
   resolved_path = NULL;
   /* the callback asks which directive this is; keep it valid for that call
    * only, so a nested include cannot leave a stale answer behind */
   saved_kind        = cpp->include_kind;
   cpp->include_kind = type;
   rval              = (*cpp->callbacks.include)( cpp->callbacks.baton, name, system,
                                    type == mulle_cpp_include_next, depth,
                                    cpp->source ? cpp->source->path : NULL,
                                    &bytes, &len, &resolved, &resolved_path);
   cpp->include_kind = saved_kind;
   if( ! rval)
   {
      /* a missing include used to vanish without a trace: a header could
       * silently lose every nested include and still preprocess "cleanly" */
      _mulle_cpp_include_missing( cpp, name, line);
      goto done;
   }
   if( ! bytes || ! resolved)
      goto done;

   /* Deduplicate by the file that was resolved, not by how it was spelled:
    * two directories may hold same-named headers, and one file may be written
    * "s.h" in one place and "./s.h" in another. #pragma once and #import
    * share this list, so the key must be the same for both. */
   key = resolved_path ? resolved_path : resolved;

   if( type != mulle_cpp_include_import &&
       _mulle_cpp_guard_skips( cpp, key))
      goto done;

   if( _mulle_cpp_name_seen( cpp, key))
      goto done;

   if( type == mulle_cpp_include_import)
      _mulle_cpp_mark_name( cpp, key);

   mulle_cpp_push_source_with_path( cpp, resolved, resolved_path, bytes, len);

done:
   mulle_buffer_done( &namebuffer);
}


static void   _mulle_cpp_do_pragma( struct mulle_cpp *cpp,
                                   struct mulle_cpp_token **tokens,
                                   size_t n, size_t i)
{
   char     buf[ 64];
   size_t   len;

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n)
      return;
   len = mulle_cpp_token_get_bytes( tokens[ i], buf, sizeof( buf) - 1);
   buf[ len] = 0;

   if( ! strcmp( buf, "once") && cpp->source &&
       (cpp->source->path || cpp->source->name))
      _mulle_cpp_mark_name( cpp, cpp->source->path ? cpp->source->path
                                                  : cpp->source->name);

   if( cpp->callbacks.pragma)
      (*cpp->callbacks.pragma)( cpp->callbacks.baton, tokens + i, n - i);
}


static void   _mulle_cpp_do_line( struct mulle_cpp *cpp,
                                 struct mulle_cpp_token **tokens,
                                 size_t n, size_t i)
{
   struct mulle_cpp_token    **expanded;
   struct mulle_cpp_token    *t;
   char                      buf[ 64];
   size_t                    len;
   size_t                    nex;
   long                      number;
   char                      *end;
   struct mulle_cpp_source   *source;
   int                       glsl;
   size_t                    line;

   source = cpp->source;
   if( ! source)
      return;

   line = _mulle_cpp_current_line( cpp);
   glsl = _mulle_cpp_dialect_is_glsl( &cpp->dialect);

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n)
   {
      _mulle_cpp_error( cpp, line, "unexpected end of file after '#line'");
      return;
   }

   /*
    * C11 6.10.4: the preprocessing tokens after `#line` are processed just as
    * in normal text, so any macro in them is replaced. This is what makes
    * `#line __LINE__` name the line the '#' is on: the argument is expanded
    * here, before the lexer has moved past the directive line.
    */
   expanded = _mulle_cpp_prescan( cpp, tokens + i, n - i, tokens[ i], &nex);
   if( ! nex)
   {
      _mulle_cpp_error( cpp, line, "unexpected end of file after '#line'");
      return;
   }

   t   = expanded[ 0];
   len = mulle_cpp_token_get_bytes( t, buf, sizeof( buf) - 1);
   buf[ len] = 0;

   number = strtol( buf, &end, 10);
   if( end == buf || *end)
   {
      _mulle_cpp_error( cpp, line, "invalid line number in '#line'");
      return;
   }

   source->line_offset = number - _mulle_cpp_lexer_get_current_line( &source->lexer);

   i = 1;
   _mulle_cpp_skip_space( expanded, nex, &i);
   if( i >= nex)
      return;

   /* GLSL ES 1.00: the second operand is the source string number, an
    * integer that __FILE__ then expands to. C instead takes a filename. */
   if( glsl)
   {
      len = mulle_cpp_token_get_bytes( expanded[ i], buf, sizeof( buf) - 1);
      buf[ len] = 0;
      number = strtol( buf, &end, 10);
      if( end == buf || *end)
         _mulle_cpp_glsl_error( cpp, line,
                                "#line source string number is not an integer");
      else
      {
         source->source_string = number;
         if( ! _mulle_cpp_at_end( expanded, nex, i + 1))
            _mulle_cpp_glsl_error( cpp, line,
                                   "extra tokens at end of '#line' directive");
      }
      return;
   }

   if( expanded[ i]->kind == mulle_cpp_token_string ||
       expanded[ i]->code == mulle_cpp_lexer_lozenge_string ||
       _mulle_cpp_token_text_is( expanded[ i], "\""))
   {
      struct mulle_buffer   namebuffer;
      char                  *full;
      size_t                namelen;

      mulle_buffer_init_default( &namebuffer);
      _mulle_cpp_token_add_to_buffer( &namebuffer, expanded[ i]);
      namelen = mulle_buffer_get_length( &namebuffer);
      full    = mulle_buffer_get_string( &namebuffer);
      if( namelen >= 2 && full[ 0] == '"' && full[ namelen - 1] == '"')
      {
         /* copy the filename without the quotes */
         source->line_file = _mulle_cpp_strdup( cpp, &full[ 1], namelen - 2);
      }
      mulle_buffer_done( &namebuffer);
   }
}


static void   _mulle_cpp_do_version( struct mulle_cpp *cpp,
                                    struct mulle_cpp_token **tokens,
                                    size_t n, size_t i)
{
   char     buf[ 256];
   size_t   len;
   long     number;
   char     *end;
   size_t   line;

   line = _mulle_cpp_current_line( cpp);

   /* "must be the first statement in the shader" */
   if( cpp->source && cpp->source->seen_content)
      _mulle_cpp_glsl_error( cpp, line,
                             "#version must come before all other content");

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n)
   {
      _mulle_cpp_glsl_error( cpp, line, "#version without a version number");
      return;
   }

   len = mulle_cpp_token_get_bytes( tokens[ i], buf, sizeof( buf) - 1);
   buf[ len] = 0;

   number = strtol( buf, &end, 10);
   if( end == buf)
   {
      _mulle_cpp_glsl_error( cpp, line, "#version without a version number");
      return;
   }
   if( *end)
      _mulle_cpp_glsl_error( cpp, line, "invalid #version");
   else if( number != 100)
      _mulle_cpp_glsl_error( cpp, line,
                             "unsupported #version, only 100 is supported");

   ++i;
   if( ! _mulle_cpp_at_end( tokens, n, i))
      _mulle_cpp_glsl_error( cpp, line, "extra tokens after #version");

   if( cpp->source)
      cpp->source->seen_content = 1;
}


static void   _mulle_cpp_do_extension( struct mulle_cpp *cpp,
                                      struct mulle_cpp_token **tokens,
                                      size_t n, size_t i)
{
   char     name[ 64];
   size_t   len;
   size_t   line;
   int      is_all;

   line = _mulle_cpp_current_line( cpp);

   /* GLSL ES 1.00: #extension must precede any non-preprocessor token */
   if( cpp->source && cpp->source->seen_token)
      _mulle_cpp_glsl_error( cpp, line,
                             "#extension must come before all other content");

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n)
   {
      _mulle_cpp_glsl_error( cpp, line,
                             "#extension without an extension name");
      return;
   }
   if( ! mulle_cpp_token_is_identifier( tokens[ i]))
   {
      _mulle_cpp_glsl_error( cpp, line, "invalid #extension name");
      return;
   }
   len       = mulle_cpp_token_get_bytes( tokens[ i], name, sizeof( name) - 1);
   name[ len] = 0;
   is_all     = ! strcmp( name, "all");
   ++i;

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n || ! _mulle_cpp_token_text_is( tokens[ i], ":"))
   {
      _mulle_cpp_glsl_error( cpp, line, "expected ':' in #extension");
      return;
   }
   ++i;

   _mulle_cpp_skip_space( tokens, n, &i);
   if( i >= n || ! mulle_cpp_token_is_identifier( tokens[ i]))
   {
      _mulle_cpp_glsl_error( cpp, line,
                             "#extension without a behaviour");
      return;
   }
   len       = mulle_cpp_token_get_bytes( tokens[ i], name, sizeof( name) - 1);
   name[ len] = 0;
   if( strcmp( name, "require") &&
       strcmp( name, "enable") &&
       strcmp( name, "warn") &&
       strcmp( name, "disable"))
   {
      _mulle_cpp_glsl_error( cpp, line, "invalid #extension behaviour");
      return;
   }
   if( is_all && ! strcmp( name, "require"))
      _mulle_cpp_glsl_error( cpp, line,
                             "'#extension all : require' is not allowed");
   ++i;

   if( ! _mulle_cpp_at_end( tokens, n, i))
      _mulle_cpp_glsl_error( cpp, line, "extra tokens after #extension");
}


static void   _mulle_cpp_do_diagnostic( struct mulle_cpp *cpp,
                                       struct mulle_cpp_token **tokens,
                                       size_t n, size_t i, int severity)
{
   struct mulle_buffer   message;
   char                  *s;
   size_t                pos;

   mulle_buffer_init_default( &message);
   for( ; i < n; i++)
      _mulle_cpp_token_add_to_buffer( &message, tokens[ i]);

   pos = mulle_buffer_get_length( &message);
   s   = mulle_buffer_get_string( &message);
   while( pos && (s[ pos - 1] == ' ' || s[ pos - 1] == '\t'))
      pos--;
   s[ pos] = 0;
   mulle_buffer_set_length( &message, pos, MULLE_BUFFER_NO_SHRINK_OR_ZEROFILL);

   _mulle_cpp_diagnostic( cpp,
                          cpp->source ? (cpp->source->line_file
                                          ? cpp->source->line_file
                                          : cpp->source->name) : NULL,
                          _mulle_cpp_current_line( cpp), 0, severity,
                          mulle_buffer_get_string( &message));
   mulle_buffer_done( &message);
}


MULLE_C_STATIC_ALWAYS_INLINE
int   mulle_cpp_is_active( struct mulle_cpp *cpp)
{
   return( cpp->is_active);
}


/* Recompute the cached active flag from the current source's conditional
 * stack. Called only when the stack changes (push/pop source, push/pop cond,
 * or a frame's active/taken bits are updated), never per token. */
static void   _mulle_cpp_recompute_active( struct mulle_cpp *cpp)
{
   struct mulle_cpp_source   *s;
   struct mulle_cpp_cond     *c;

   s = cpp->source;
   if( ! s)
   {
      cpp->is_active = 0;
      return;
   }
   for( c = s->cond; c; c = c->next)
      if( ! c->active)
      {
         cpp->is_active = 0;
         return;
      }
   cpp->is_active = 1;
}


static struct mulle_cpp_cond  *
   _mulle_cpp_push_cond( struct mulle_cpp *cpp, int parent_active)
{
   struct mulle_cpp_cond   *c;

   c                = _mulle_cpp_alloc( cpp, sizeof( *c), sizeof( void *));
   c->parent_active = parent_active;
   c->line          = _mulle_cpp_current_line( cpp);
   c->next          = cpp->source->cond;
   cpp->source->cond = c;
   return( c);
}


static void   _mulle_cpp_pop_cond( struct mulle_cpp *cpp)
{
   if( cpp->source && cpp->source->cond)
      cpp->source->cond = cpp->source->cond->next;
}


/* Only the conditionals mutate a source's conditional stack, so only they can
 * change the cached active flag. */
static int   _mulle_cpp_directive_is_conditional( enum mulle_cpp_directive d)
{
   switch( d)
   {
   case mulle_cpp_directive_if :
   case mulle_cpp_directive_ifdef :
   case mulle_cpp_directive_ifndef :
   case mulle_cpp_directive_elif :
   case mulle_cpp_directive_else :
   case mulle_cpp_directive_endif :
      return( 1);
   default :
      return( 0);
   }
}


/* Every directive token except a #define body is consumed by the handler
 * during this very call, so it need not outlive the function: build those in
 * stack slots instead of the token arena, and only fall back to the arena for
 * #define bodies and for shapes (several ranges, extra newlines) that do not
 * fit a slot. */
#define MULLE_CPP_DIRECTIVE_SLOTS   16

struct mulle_cpp_directive_slot
{
   struct mulle_cpp_token   token;
   struct mulle_cpp_lexer_range       range;
};


static enum mulle_cpp_directive
   _mulle_cpp_consume_directive( struct mulle_cpp *cpp, struct mulle_cpp_lexer *l)
{
   enum mulle_cpp_directive          directive;
   struct mulle_cpp_directive_slot   slots[ MULLE_CPP_DIRECTIVE_SLOTS];
   struct mulle_cpp_source           *entry_source;
   struct mulle_cpp_token            **tokens;
   struct mulle_cpp_token            *token;
   mulle_cpp_lexer_code_t                      code;
   size_t                            n;
   size_t                            capacity;
   size_t                            nameindex;
   char                              name[ 16];
   int                               parent_active;
   int                               persist_body;

   directive     = mulle_cpp_directive_none;
   tokens        = cpp->directive_tokens;
   n             = 0;
   capacity      = cpp->directive_tokens_cap;
   nameindex     = (size_t) -1;
   persist_body  = 0;
   parent_active = mulle_cpp_is_active( cpp);

   /* diagnostics below must point at the '#' line, not at the newline the
    * directive consumption advances to */
   entry_source = cpp->source;
   if( entry_source)
      entry_source->directive_line =
         (size_t) (long) (_mulle_cpp_lexer_get_current_line( &entry_source->lexer) +
                          entry_source->line_offset);

   for( ;;)
   {
      _mulle_cpp_lexer_next( l);
      code = _mulle_cpp_lexer_get_code( l);

      if( mulle_cpp_lexer_code_is_eof( code) || mulle_cpp_lexer_code_is_newline( code))
         break;

      /* In an inactive region the #define and the non-conditional handlers
       * never look at their tokens, so skip building them. #elif must keep
       * them: it evaluates whenever its own frame's parent was active, even
       * when the stack as a whole is currently inactive, the #ifdef variants
       * need the identifier, and #else/#endif check for trailing tokens. */
      if( ! parent_active &&
          nameindex != (size_t) -1 &&
          directive != mulle_cpp_directive_ifdef &&
          directive != mulle_cpp_directive_ifndef &&
          directive != mulle_cpp_directive_elif &&
          directive != mulle_cpp_directive_else &&
          directive != mulle_cpp_directive_endif)
         continue;

      if( persist_body)
         token = _mulle_cpp_make_token_persist( cpp, l, &cpp->arena);
      else
      {
         token = NULL;
         if( n < MULLE_CPP_DIRECTIVE_SLOTS &&
             ! l->token.extra_newlines &&
             _mulle_cpp_lexer_rangearray_get_count( &l->token.ranges) == 1)
         {
            struct mulle_cpp_directive_slot   *slot;

            slot          = &slots[ n];
            token         = &slot->token;
            slot->range   = *_mulle_cpp_lexer_rangearray_get( &l->token.ranges, 0);
            token->code   = code;
            token->kind   = _mulle_cpp_token_kind_for_code( code);
            token->line   = _mulle_cpp_lexer_get_current_line( l);
            token->flags  = 0;
            token->ranges = &slot->range;
            if( cpp->source)
            {
               token->line += cpp->source->line_offset;
               token->file  = cpp->source->line_file ? cpp->source->line_file
                                                     : cpp->source->name;
            }
         }
         else
            token = _mulle_cpp_make_token( cpp, l);
      }
      if( ! token)
         continue;

      if( n == capacity)
      {
         struct mulle_cpp_token   **grown;
         size_t                   newcap;

         newcap = capacity ? capacity * 2 : 16;
         grown  = mulle_allocator_realloc( cpp->allocator, tokens, newcap * sizeof( *grown));
         tokens   = grown;
         capacity = newcap;
      }
      tokens[ n++] = token;

      if( directive == mulle_cpp_directive_none &&
          nameindex == (size_t) -1 &&
          mulle_cpp_lexer_code_is_identifier( code) &&
          ! mulle_cpp_lexer_code_is_space( code))
      {
         char                 *bytes;
         size_t               len;
         struct mulle_cpp_lexer_range   *range;

         /* a directive name is nearly always a single range: dispatch on it
          * where it lies instead of copying it into a scratch buffer */
         if( mulle_cpp_token_get_nranges( token) == 1)
         {
            range = mulle_cpp_token_get_range( token, 0);
            len   = (size_t) (range->end - range->start);
            bytes = range->start;
         }
         else
         {
            len        = mulle_cpp_token_get_bytes( token, name, sizeof( name) - 1);
            name[ len] = 0;
            bytes      = name;
         }
         directive  = _mulle_cpp_directive_lookup( bytes, len);
         nameindex  = n - 1;
         /* gather the rest of a #define straight into the persistent arena so
          * parse_define need not deep-copy the body a second time */
         persist_body = parent_active &&
                        (directive == mulle_cpp_directive_define);
      }
   }

   if( nameindex != (size_t) -1)
   {
      struct mulle_cpp_cond   *c;
      int                     value;
      size_t                  rest;

      rest = nameindex + 1;

      /* a directive outside #version is content, and #version must be first */
      if( parent_active &&
          directive != mulle_cpp_directive_version &&
          directive != mulle_cpp_directive_none &&
          cpp->source)
         cpp->source->seen_content = 1;

      /* every directive except the wrapper's own #ifndef/#define/#endif
       * invalidates the detection when it appears outside the guard */
      if( directive != mulle_cpp_directive_ifndef &&
          directive != mulle_cpp_directive_define &&
          directive != mulle_cpp_directive_endif)
         _mulle_cpp_poison_wrapper( cpp);

      switch( directive)
      {
      case mulle_cpp_directive_define :
         if( parent_active)
         {
            if( ! _mulle_cpp_parse_define( cpp, tokens, n, rest, persist_body, 1))
               _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                                 "syntax error in macro definition");
            if( cpp->source &&
                cpp->source->wrapper_state == mulle_cpp_wrapper_ifndef)
            {
               struct mulle_buffer   namebuffer;
               char                  *key;
               size_t                j;

               j = rest;
               _mulle_cpp_skip_space( tokens, n, &j);
               if( j < n && mulle_cpp_token_is_identifier( tokens[ j]))
               {
                  mulle_buffer_init_default( &namebuffer);
                  _mulle_cpp_token_add_to_buffer( &namebuffer, tokens[ j]);
                  key = mulle_buffer_get_string( &namebuffer);
                  if( cpp->source->wrapper_key &&
                      ! strcmp( key, cpp->source->wrapper_key))
                     cpp->source->wrapper_state = mulle_cpp_wrapper_define;
                  mulle_buffer_done( &namebuffer);
               }
            }
            else if( cpp->source &&
                     cpp->source->wrapper_state == mulle_cpp_wrapper_endif)
               cpp->source->wrapper_state = mulle_cpp_wrapper_poisoned;
         }
         break;
      case mulle_cpp_directive_undef :
         if( parent_active)
            _mulle_cpp_do_undef( cpp, tokens, n, rest);
         break;

      case mulle_cpp_directive_if :
         c = _mulle_cpp_push_cond( cpp, parent_active);
         if( c && parent_active)
         {
            const char   *diag;

            value = 0;
            diag  = NULL;
            if( _mulle_cpp_evaluate_tokens( cpp, tokens + rest, n - rest,
                                           &value, &diag))
            {
               c->active = value != 0;
               c->taken  = c->active;
            }
            else
               _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                                 diag ? diag
                                      : "#if requires an integer constant expression");
         }
         break;

      case mulle_cpp_directive_ifdef :
      case mulle_cpp_directive_ifndef :
         c = _mulle_cpp_push_cond( cpp, parent_active);
         if( c && parent_active)
         {
            struct mulle_buffer   namebuffer;
            char                  *name;
            size_t                len;
            size_t                j;

            j = rest;
            _mulle_cpp_skip_space( tokens, n, &j);
            value = 0;
            if( j >= n || ! mulle_cpp_token_is_identifier( tokens[ j]))
               _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                                 "macro names must be identifiers");
            else
            {
               mulle_buffer_init_default( &namebuffer);
               len = _mulle_cpp_token_add_to_buffer( &namebuffer, tokens[ j]);
               name = mulle_buffer_get_string( &namebuffer);
               /* the __has_* operators are predefined names, not macros:
                * real headers gate on `#ifdef __has_attribute` */
               value = _mulle_cpp_operator_name( name, len) ||
                       mulle_cpp_find_macro( cpp, name) != NULL;
               mulle_buffer_done( &namebuffer);
               ++j;
               if( ! _mulle_cpp_at_end( tokens, n, j))
                  _mulle_cpp_constraint( cpp, _mulle_cpp_current_line( cpp),
                                         directive == mulle_cpp_directive_ifdef
                                            ? "extra tokens at end of '#ifdef' directive"
                                            : "extra tokens at end of '#ifndef' directive");
            }
            if( directive == mulle_cpp_directive_ifndef)
               value = ! value;
            c->active = value != 0;
            c->taken  = c->active;
         }

         if( directive == mulle_cpp_directive_ifndef && parent_active &&
             cpp->source)
         {
            if( cpp->source->wrapper_state == mulle_cpp_wrapper_unknown)
            {
               struct mulle_buffer   namebuffer;
               char                  *key;
               size_t                keylen;
               size_t                j;

               j = rest;
               _mulle_cpp_skip_space( tokens, n, &j);
               if( j < n && mulle_cpp_token_is_identifier( tokens[ j]))
               {
                  mulle_buffer_init_default( &namebuffer);
                  keylen = _mulle_cpp_token_add_to_buffer( &namebuffer,
                                                           tokens[ j]);
                  key    = mulle_buffer_get_string( &namebuffer);
                  cpp->source->wrapper_state = mulle_cpp_wrapper_ifndef;
                  cpp->source->wrapper_key   = _mulle_cpp_strdup( cpp, key,
                                                                 keylen);
                  mulle_buffer_done( &namebuffer);
               }
            }
            else if( cpp->source->wrapper_state == mulle_cpp_wrapper_endif)
               cpp->source->wrapper_state = mulle_cpp_wrapper_poisoned;
         }
         break;

      case mulle_cpp_directive_elif :
         c = cpp->source->cond;
         if( ! c || c->is_else)
         {
            _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                              "#elif without #if");
            break;
         }
         if( ! c->parent_active || c->taken)
            c->active = 0;
         else
         {
            const char   *diag;

            value = 0;
            diag  = NULL;
            if( _mulle_cpp_evaluate_tokens( cpp, tokens + rest, n - rest,
                                           &value, &diag))
            {
               c->active = value != 0;
               c->taken  = c->active;
            }
            else
               _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                                 diag ? diag
                                      : "#elif requires an integer constant expression");
         }
         break;

      case mulle_cpp_directive_else :
         if( ! _mulle_cpp_at_end( tokens, n, rest))
            _mulle_cpp_constraint( cpp, _mulle_cpp_current_line( cpp),
                                   "extra tokens at end of '#else' directive");
         c = cpp->source->cond;
         if( ! c || c->seen_else)
         {
            _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                              "#else without #if");
            break;
         }
         c->seen_else = 1;
         c->is_else   = 1;
         if( ! c->parent_active || c->taken)
            c->active = 0;
         else
         {
            c->active = 1;
            c->taken  = 1;
         }
         break;

      case mulle_cpp_directive_endif :
         if( ! _mulle_cpp_at_end( tokens, n, rest))
            _mulle_cpp_constraint( cpp, _mulle_cpp_current_line( cpp),
                                   "extra tokens at end of '#endif' directive");
         if( ! cpp->source->cond)
         {
            _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                              "#endif without #if");
            break;
         }
         _mulle_cpp_pop_cond( cpp);
         /* the wrapper's #endif is a top level one: the stack is empty now */
         if( cpp->source && ! cpp->source->cond &&
             cpp->source->wrapper_state == mulle_cpp_wrapper_define)
            cpp->source->wrapper_state = mulle_cpp_wrapper_endif;
         break;

      case mulle_cpp_directive_include :
         if( parent_active)
         {
            if( cpp->dialect.allow_include)
               _mulle_cpp_do_include( cpp, tokens, n, rest,
                                     mulle_cpp_include_normal);
            else
               _mulle_cpp_glsl_error( cpp, _mulle_cpp_current_line( cpp),
                                      "#include is not supported in GLSL ES 1.00");
         }
         break;

      case mulle_cpp_directive_import :
         if( parent_active)
         {
            if( cpp->dialect.allow_include)
               _mulle_cpp_do_include( cpp, tokens, n, rest,
                                     mulle_cpp_include_import);
            else
               _mulle_cpp_glsl_error( cpp, _mulle_cpp_current_line( cpp),
                                      "#import is not supported in GLSL ES 1.00");
         }
         break;

      case mulle_cpp_directive_include_next :
         if( parent_active)
         {
            if( cpp->dialect.allow_include)
               _mulle_cpp_do_include( cpp, tokens, n, rest,
                                     mulle_cpp_include_next);
            else
               _mulle_cpp_glsl_error( cpp, _mulle_cpp_current_line( cpp),
                                      "#include_next is not supported in GLSL ES 1.00");
         }
         break;

      case mulle_cpp_directive_line :
         if( parent_active)
            _mulle_cpp_do_line( cpp, tokens, n, rest);
         break;

      case mulle_cpp_directive_pragma :
         if( parent_active)
            _mulle_cpp_do_pragma( cpp, tokens, n, rest);
         break;

      case mulle_cpp_directive_version :
         if( parent_active && cpp->dialect.allow_version)
            _mulle_cpp_do_version( cpp, tokens, n, rest);
         break;

      case mulle_cpp_directive_extension :
         if( parent_active && cpp->dialect.allow_extension)
            _mulle_cpp_do_extension( cpp, tokens, n, rest);
         break;

      case mulle_cpp_directive_error :
         if( parent_active)
            _mulle_cpp_do_diagnostic( cpp, tokens, n, rest, 2);
         break;

      case mulle_cpp_directive_warning :
         if( parent_active)
            _mulle_cpp_do_diagnostic( cpp, tokens, n, rest, 1);
         break;

      default :
         if( directive == mulle_cpp_directive_unknown)
            _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                              "unknown directive");
         break;
      }
      /* if/elif/else/endif mutate the conditional stack; refresh the cache */
      if( _mulle_cpp_directive_is_conditional( directive))
         _mulle_cpp_recompute_active( cpp);
   }

   if( entry_source)
      entry_source->directive_line = 0;

   cpp->directive_tokens     = tokens;
   cpp->directive_tokens_cap = capacity;
   return( directive);
}


/* Inside an inactive region the conditional directives are the only ones with
 * an effect, and only through the nesting they push and pop: no condition is
 * evaluated, no macro is defined, no file is opened and no diagnostic is
 * emitted. Lexing such a line token by token to dispatch it through the full
 * directive switch was the largest single directive cost on mulle-core.h
 * (53,311 entries at about 1,000 instructions each). Read the keyword where it
 * lies instead and leave the rest of the line to the caller's ignore scan,
 * which stops only at a '#' in column zero and can therefore not mistake a '#'
 * inside an #error text for a directive.
 *
 * Being inactive does not mean no branch can turn output back on: an #else or
 * #elif whose frame had an active parent and has not taken a branch yet does
 * exactly that. #elif needs its expression, and #else and #endif carry a
 * trailing-token constraint the full path enforces even while inactive, so
 * those three lines are handed back to it.
 */
static void   _mulle_cpp_skip_inactive_directive( struct mulle_cpp *cpp,
                                                  struct mulle_cpp_lexer *l)
{
   enum mulle_cpp_directive   directive;
   struct mulle_cpp_cond      *c;
   struct mulle_cpp_lexer_range         *range;
   char                       *p;
   char                       *sentinel;
   char                       *name;
   size_t                     len;

   /* only a plain '#' with a single range can be read in place */
   if( l->token.extra_newlines ||
       _mulle_cpp_lexer_rangearray_get_count( &l->token.ranges) != 1)
   {
      (void) _mulle_cpp_consume_directive( cpp, l);
      return;
   }

   range    = _mulle_cpp_lexer_rangearray_get( &l->token.ranges, 0);
   sentinel = l->file_end;
   p        = range->end;
   while( p < sentinel && (*p == ' ' || *p == '\t'))
      p++;
   name = p;
   while( p < sentinel &&
          ((*p >= 'a' && *p <= 'z') || (*p >= 'A' && *p <= 'Z') ||
           (*p >= '0' && *p <= '9') || *p == '_'))
      p++;
   len = (size_t) (p - name);

   /* a null directive or a name we can not bound: let the slow path have it */
   if( ! len)
   {
      (void) _mulle_cpp_consume_directive( cpp, l);
      return;
   }

   directive = _mulle_cpp_directive_lookup( name, len);

   /* #else and #endif carry a trailing-token constraint that the full path
    * enforces even inside an inactive region. Lex just those two lines so the
    * diagnostic is not swallowed by the caller's ignore scan. */
   if( directive == mulle_cpp_directive_else ||
       directive == mulle_cpp_directive_endif)
   {
      (void) _mulle_cpp_consume_directive( cpp, l);
      return;
   }

   if( directive != mulle_cpp_directive_ifndef &&
       directive != mulle_cpp_directive_define &&
       directive != mulle_cpp_directive_endif)
      _mulle_cpp_poison_wrapper( cpp);

   switch( directive)
   {
   case mulle_cpp_directive_if :
   case mulle_cpp_directive_ifdef :
   case mulle_cpp_directive_ifndef :
      /* the parent is inactive, so this frame is too and its condition is
       * never evaluated - gcc does not evaluate skipped conditions either */
      c         = _mulle_cpp_push_cond( cpp, 0);
      c->active = 0;
      c->taken  = 0;
      break;

   case mulle_cpp_directive_elif :
      c = cpp->source->cond;
      if( ! c || c->is_else)
         break;
      if( ! c->parent_active || c->taken)
      {
         c->active = 0;
         break;
      }
      /* the parent is active and no branch was taken: this #elif can switch
       * output back on and therefore needs its expression evaluated */
      (void) _mulle_cpp_consume_directive( cpp, l);
      return;

   default :
      /* #define, #include, #error, #pragma and friends are inert here */
      break;
   }

   /* #else and #endif - the only inactive directives that can leave the region
    * - were handed to the full path above. Every case left here pushes or keeps
    * an inactive frame and returns mid-line, where the caller's ignore scan
    * picks up. */
}


/* Inlined into _mulle_cpp_next_token: at a token rate of one call per token
 * the call/return and callee-saved register traffic of an out-of-line frame
 * is a measurable share of the per-token cost. Non-recursive since the EOF
 * path continues the loop instead of reentering, so this is safe. */
MULLE_C_STATIC_ALWAYS_INLINE
int   _mulle_cpp_next_raw_token( struct mulle_cpp *cpp,
                                 struct mulle_cpp_token **token)
{
   struct mulle_cpp_lexer   *l;
   mulle_cpp_lexer_code_t   code;

   /* all callers are internal and pass a live cpp and token */
   *token = NULL;

   if( cpp->npushback)
   {
      *token = cpp->pushback[ --cpp->npushback];
      /*
       * A read-ahead token did not come through the lexer, so the cached
       * identifier hash still describes the token before it.  Leaving it
       * stale made the macro lookup miss and emit the name raw: a
       * `MULLE_C_DEFER` that invocation lookahead had pushed back stopped
       * expanding inside MULLE_C_OBSTRUCT's replacement.
       */
      if( mulle_cpp_token_is_identifier( *token))
      {
         char     buf[ 256];
         size_t   n;

         cpp->id_hash = _mulle_cpp_macro_hash_len(
                           _mulle_cpp_token_span( *token, buf, sizeof( buf), &n),
                           n);
      }
      _mulle_cpp_update_can_reuse( cpp);
      return( mulle_cpp_ok);
   }

   if( ! cpp->source)
      return( mulle_cpp_need_input);

   for( ;;)
   {
      l = &cpp->source->lexer;

      if( ! mulle_cpp_is_active( cpp))
      {
         /* Skip the region token by token and stop at each '#' directive.
          *
          * The lexer's bulk ignored scan is faster, but it looks for a '#' at
          * the start of a line in the raw bytes: a header that mentions a
          * directive in a comment, as sys/cdefs.h does, then opens a
          * conditional that never closes and the include fails with
          * "unterminated #if". Lexing normally keeps comments, literals and
          * continuations out of the search. */
         _mulle_cpp_lexer_unset_ignore_until_cpp( l);
         for( ;;)
         {
            _mulle_cpp_lexer_next( l);
            code = _mulle_cpp_lexer_get_code( l);
            if( code == mulle_cpp_lexer_cpp ||
                mulle_cpp_lexer_code_is_eof( code))
               break;
         }

         if( code == mulle_cpp_lexer_cpp)
         {
            _mulle_cpp_skip_inactive_directive( cpp, l);
            if( mulle_cpp_lexer_code_is_eof( _mulle_cpp_lexer_get_code( l)))
            {
               mulle_cpp_pop_source( cpp);
               if( ! cpp->source)
                  return( mulle_cpp_eof);
            }
            continue;
         }

         mulle_cpp_pop_source( cpp);
         if( ! cpp->source)
            return( mulle_cpp_eof);
         continue;
      }

      _mulle_cpp_lexer_unset_ignore_until_cpp( l);
      _mulle_cpp_lexer_next( l);
      code = _mulle_cpp_lexer_get_code( l);

      /* whitespace before a directive is swallowed by the lexer as ignored */
      while( code == mulle_cpp_lexer_ignored)
      {
         _mulle_cpp_lexer_next( l);
         code = _mulle_cpp_lexer_get_code( l);
      }

      if( code == mulle_cpp_lexer_error_truncated_multiline_comment)
         _mulle_cpp_error( cpp, _mulle_cpp_current_line( cpp),
                           "unterminated comment");

      if( code == mulle_cpp_lexer_cpp)
      {
         (void) _mulle_cpp_consume_directive( cpp, l);
         code = _mulle_cpp_lexer_get_code( l);
         if( mulle_cpp_lexer_code_is_eof( code))
         {
            mulle_cpp_pop_source( cpp);
            if( ! cpp->source)
               return( mulle_cpp_eof);
         }
         continue;
      }

      if( mulle_cpp_lexer_code_is_eof( code))
      {
         /* a source just ended: continue with the one below it instead of
          * reentering this function, which keeps it non-recursive and its
          * stack frame small for every token */
         mulle_cpp_pop_source( cpp);
         if( ! cpp->source)
            return( mulle_cpp_eof);
         continue;
      }

      /* a real token outside the wrapper invalidates the detection */
      _mulle_cpp_poison_wrapper( cpp);
      /* and it is content, which #version may not be preceded by; comments,
       * whitespace and the line ends themselves are not content */
      if( cpp->source &&
          ! mulle_cpp_lexer_code_is_newline( code) &&
          ! mulle_cpp_lexer_code_is_space( code) &&
          code != mulle_cpp_lexer_eol_comment &&
          code != mulle_cpp_lexer_multiline_comment)
         cpp->source->seen_content = 1;
      if( cpp->source &&
          ! mulle_cpp_lexer_code_is_newline( code) &&
          ! mulle_cpp_lexer_code_is_space( code) &&
          code != mulle_cpp_lexer_eol_comment &&
          code != mulle_cpp_lexer_multiline_comment)
         cpp->source->seen_token = 1;
      break;
   }

    /* the lexer hashed an identifier as it scanned it; stash it so the
     * immediate macro lookup in next_token need not rehash the text */
    cpp->id_hash = mulle_cpp_lexer_code_is_identifier( code) ? (unsigned int) _mulle_cpp_lexer_get_hash( l)
                                                   : 0;

    /* Streaming fast path: at top level a token is handed back in the reusable
     * slot, avoiding an arena allocation. cpp->can_reuse is false while any
     * expansion/pushback/busy state could retain the slot. */
    if( cpp->can_reuse)
    {
       *token = _mulle_cpp_make_token_reuse( cpp, l);
       if( *token)
          return( mulle_cpp_ok);
    }

    *token = _mulle_cpp_make_token( cpp, l);
    if( ! *token)
       return( mulle_cpp_error);

    return( mulle_cpp_ok);
}


static struct mulle_cpp_token  *
   _mulle_cpp_new_token_bytes( struct mulle_cpp *cpp, const char *bytes,
                              size_t len, enum mulle_cpp_token_kind kind,
                              mulle_cpp_lexer_code_t code)
{
   struct mulle_cpp_token   *token;
   struct mulle_cpp_lexer_range       *range;
   char                     *copy;

   if( cpp->simple_layout)
      token = _mulle_cpp_alloc_token_common( cpp);
   else
      token = _mulle_cpp_alloc_token_arena( cpp, &cpp->token_arena, 1, 0);
   /* the arena hands out zeroed memory and the allocator set token->ranges to
    * the single trailing range slot */
   copy = _mulle_cpp_alloc_token_mem( cpp, len + 1, 1);
   memcpy( copy, bytes, len);
   copy[ len] = 0;

   range        = token->ranges;
   range->start = copy;
   range->end   = copy + len;

   token->code    = code;
   token->kind    = kind;
   return( token);
}


static int   _mulle_cpp_pushback_token( struct mulle_cpp *cpp,
                                       struct mulle_cpp_token *token)
{
   if( cpp->npushback == cpp->pushback_cap)
   {
      size_t                     newcap;
      struct mulle_cpp_token   **grown;

      newcap = cpp->pushback_cap ? cpp->pushback_cap * 2 : 16;
      grown  = mulle_allocator_realloc( cpp->allocator, cpp->pushback, newcap * sizeof( *grown));
      cpp->pushback    = grown;
      cpp->pushback_cap = newcap;
   }
   cpp->pushback[ cpp->npushback++] = token;
   _mulle_cpp_update_can_reuse( cpp);
   return( mulle_cpp_ok);
}


static void   _mulle_cpp_push_expansion( struct mulle_cpp *cpp,
                                        struct mulle_cpp_macro *macro,
                                        struct mulle_cpp_token **tokens,
                                        size_t n,
                                        struct mulle_cpp_token *site)
{
   struct mulle_cpp_expansion   *frame;

   frame = _mulle_cpp_alloc_token_mem( cpp, sizeof( *frame), sizeof( void *));
   frame->tokens  = tokens;
   frame->n       = n;
   frame->i       = 0;
   frame->macro   = macro;
   frame->line    = site ? site->line : 0;
   frame->file    = site ? site->file : NULL;
   frame->next    = cpp->expansion;
   cpp->expansion = frame;
   _mulle_cpp_update_can_reuse( cpp);
   if( macro)
      macro->expanding++;
}


/* copy a token's bytes into a freshly allocated C string (arena) */
static char   *_mulle_cpp_token_strdup( struct mulle_cpp *cpp,
                                       struct mulle_cpp_token *token,
                                       size_t *lenp)
{
   char     *s;
   size_t   len;

   len = mulle_cpp_token_get_length( token);
   s   = _mulle_cpp_alloc_token_mem( cpp, len + 1, 1);
   mulle_cpp_token_get_bytes( token, s, len);
   s[ len] = 0;
   if( lenp)
      *lenp = len;
   return( s);
}


static struct mulle_cpp_token  *
   _mulle_cpp_stringize( struct mulle_cpp *cpp,
                        struct mulle_cpp_token **tokens, size_t n)
{
   struct mulle_cpp_token   *result;
   char                     *buf;
   size_t                   len;
   size_t                   i;
   size_t                   k;
   size_t                   pos;
   size_t                   tlen;
   char                     *tmp;
   int                      pending_space;

   /*
    * C11 6.10.3.2: white space before and after the argument is dropped, a
    * run of white space between two preprocessing tokens becomes one space,
    * and `\` and `"` inside the argument are escaped. Copying the tokens
    * verbatim put a raw newline and raw quotes into the literal: glibc's
    * assert() stringizes a multi-line expression, and a C compiler reads the
    * result as an unterminated string. Every case that used assert() failed
    * to build because of it.
    */
   len = 2; /* quotes */
   for( i = 0; i < n; i++)
      len += mulle_cpp_token_get_length( tokens[ i]) + 1;

   buf = _mulle_cpp_alloc_token_mem( cpp, len + 1, 1);

   pos           = 0;
   pending_space = 0;
   buf[ pos++]   = '"';
   for( i = 0; i < n; i++)
   {
      /*
       * `mulle_cpp_token_is_space` is only the whitespace kind. A newline or
       * a comment between two tokens is white space in the sense of 6.10.3.2
       * as well, and assert()'s argument spans a newline.
       */
      if( mulle_cpp_token_is_space( tokens[ i]) ||
          mulle_cpp_token_is_newline( tokens[ i]) ||
          tokens[ i]->code == mulle_cpp_lexer_eol_comment ||
          tokens[ i]->code == mulle_cpp_lexer_multiline_comment)
      {
         pending_space = (pos > 1);   /* never at the front */
         continue;
      }
      if( pending_space)
      {
         buf[ pos++]   = ' ';
         pending_space = 0;
      }

      tmp = _mulle_cpp_token_strdup( cpp, tokens[ i], &tlen);
      for( k = 0; k < tlen; k++)
      {
         if( tmp[ k] == '\\' || tmp[ k] == '"')
            buf[ pos++] = '\\';
         buf[ pos++] = tmp[ k];
      }
   }
   buf[ pos++] = '"';
   buf[ pos]   = 0;

   result = _mulle_cpp_new_token_bytes( cpp, buf, pos, mulle_cpp_token_string,
                                       mulle_cpp_lexer_string);
   return( result);
}


static struct mulle_cpp_token  *
   _mulle_cpp_paste( struct mulle_cpp *cpp, struct mulle_cpp_token *a,
                    struct mulle_cpp_token *b)
{
   char     *abuf;
   char     *bbuf;
   char     *joined;
   size_t   alen;
   size_t   blen;
   struct mulle_cpp_token   *token;

   abuf = _mulle_cpp_token_strdup( cpp, a, &alen);
   bbuf = _mulle_cpp_token_strdup( cpp, b, &blen);

   joined = _mulle_cpp_alloc_token_mem( cpp, alen + blen + 1, 1);
   memcpy( joined, abuf, alen);
   memcpy( joined + alen, bbuf, blen);
   joined[ alen + blen] = 0;

   token = _mulle_cpp_new_token_bytes( cpp, joined, alen + blen,
                                      a->kind, a->code);
   return( token);
}


static int   _mulle_cpp_arg_index( struct mulle_cpp_macro *macro,
                                  struct mulle_cpp_token *t)
{
   size_t i;

   if( ! mulle_cpp_token_is_identifier( t))
      return( -1);
   /* _mulle_cpp_token_text_is compares the full token, so a parameter name
    * longer than any scratch buffer still matches correctly */
   for( i = 0; i < macro->nparams; i++)
      if( _mulle_cpp_token_text_is( t, macro->params[ i]))
         return( (int) i);
   return( -1);
}


static int   _mulle_cpp_is_variadic_ident( struct mulle_cpp_macro *macro,
                                          struct mulle_cpp_token *t)
{
   const char   *name;

   if( ! macro->is_variadic || ! mulle_cpp_token_is_identifier( t))
      return( 0);
   name = macro->variadic_name ? macro->variadic_name : "__VA_ARGS__";
   return( _mulle_cpp_token_text_is( t, name));
}


/*
 * Like _mulle_cpp_next_raw_token, but first drains the current macro
 * expansion frame. Used while gathering a function-macro invocation so
 * that a call produced by an expansion (e.g. SQUARE(MAX(1,2))) sees its
 * own arguments instead of skipping past the frame to the source.
 */
static int   _mulle_cpp_next_unexpanded( struct mulle_cpp *cpp,
                                        struct mulle_cpp_token **token)
{
   struct mulle_cpp_expansion   *frame;
   struct mulle_cpp_macro       *macro;

   /*
    * Descend through exhausted expansion frames instead of jumping straight to
    * raw input. A function-like invocation produced at the end of one
    * replacement can continue with its '(' in an enclosing frame (f(2)(9)
    * through `#define f(a) a *g`, `#define g(a) f(a)`), and its arguments live
    * in that frame too. Retire each exhausted frame exactly as the expanding
    * path does, so `expanding` is decremented once.
    *
    * The argument-prescan sentinel is a hard boundary: report end-of-frame
    * WITHOUT retiring it, so invocation lookahead (which uses this routine)
    * cannot consume it and leak the token that follows the invocation into the
    * argument. The prescan loop itself retires it, in _mulle_cpp_next_token.
    */
   for( ;;)
   {
      /* read-ahead tokens come first, see _mulle_cpp_next_token */
      if( cpp->npushback)
      {
         *token = cpp->pushback[ --cpp->npushback];
         _mulle_cpp_update_can_reuse( cpp);
         return( mulle_cpp_ok);
      }

      frame = cpp->expansion;
      if( ! frame)
         return( _mulle_cpp_next_raw_token( cpp, token));

      if( frame->i < frame->n)
      {
         *token = frame->tokens[ frame->i++];
         return( mulle_cpp_ok);
      }

      if( frame == cpp->prescan_stop)
         return( mulle_cpp_eof);

      macro          = frame->macro;
      cpp->expansion = frame->next;
      _mulle_cpp_update_can_reuse( cpp);
      if( macro && macro->expanding)
         macro->expanding--;
   }
}


/*
 * Surrounding whitespace of a macro argument is not significant (C11
 * 6.10.3p10); drop it so that ## pastes the meaningful tokens.
 */
static void   _mulle_cpp_trim_arg( struct mulle_cpp_token ***tokensp,
                                  size_t *np)
{
   struct mulle_cpp_token   **tokens;
   size_t                   n;

   tokens = *tokensp;
   n      = *np;

   while( n && mulle_cpp_token_is_space( tokens[ 0]))
   {
      tokens++;
      n--;
   }
   while( n && mulle_cpp_token_is_space( tokens[ n - 1]))
      n--;

   *tokensp = tokens;
   *np      = n;
}


/*
 * Collect the arguments of a function-like macro invocation. On entry the
 * '(' has already been consumed. Reads raw tokens up to the matching ')'.
 * Arguments are split on top-level commas and deep-copied into the arena.
 * Returns the number of arguments, or -1 on error. `*argsp` is arena-owned.
 * `*close_linep` receives the line of the closing ')', which GLSL uses as the
 * rescan line of the replacement list (see _mulle_cpp_expand_macro).
 */
static int   _mulle_cpp_collect_args( struct mulle_cpp *cpp,
                                     struct mulle_cpp_arg **argsp,
                                     size_t *close_linep)
{
   struct mulle_cpp_arg     *args;
   struct mulle_cpp_arg     *grown;
   struct mulle_cpp_token   **cur;
   struct mulle_cpp_token   *t;
   struct mulle_cpp_token   *copy;
   size_t                   nargs;
   size_t                   cap;
   size_t                   ncur;
   size_t                   curcap;
   int                      depth;
   int                      rval;

   *close_linep = 0;
   args   = NULL;
   nargs  = 0;
   cap    = 0;
   cur    = NULL;
   ncur   = 0;
   curcap = 0;
   depth  = 0;

   for( ;;)
   {
      rval = _mulle_cpp_next_unexpanded( cpp, &t);
      if( rval != mulle_cpp_ok)
         return( -1);

      if( _mulle_cpp_token_text_is( t, "("))
         depth++;
      else if( _mulle_cpp_token_text_is( t, ")"))
      {
         if( depth == 0)
         {
            *close_linep = t->line;
            break;
         }
         depth--;
      }

      if( depth == 0 && _mulle_cpp_token_text_is( t, ","))
      {
         /* finish current argument */
         if( nargs == cap)
         {
            cap   = cap ? cap * 2 : 4;
            grown = _mulle_cpp_alloc_token_mem( cpp, cap * sizeof( *grown),
                                     sizeof( void *));
            if( nargs)
               memcpy( grown, args, nargs * sizeof( *grown));
            args = grown;
         }
         args[ nargs].tokens = cur;
         args[ nargs].n      = ncur;
         _mulle_cpp_trim_arg( &args[ nargs].tokens, &args[ nargs].n);
         nargs++;
         cur    = NULL;
         ncur   = 0;
         curcap = 0;
         continue;
      }

      if( ncur == curcap)
      {
         struct mulle_cpp_token   **g;
         size_t                   nc;

         nc = curcap ? curcap * 2 : 8;
         g  = _mulle_cpp_alloc_token_mem( cpp, nc * sizeof( *g), sizeof( void *));
         if( ncur)
            memcpy( g, cur, ncur * sizeof( *g));
         cur    = g;
         curcap = nc;
      }
      copy = _mulle_cpp_copy_token_arena( cpp, t, &cpp->token_arena);
      cur[ ncur++] = copy;
   }

   /* finish last argument (also handles zero-arg invocation specially) */
   if( nargs == 0 && ncur == 0)
   {
      /* "()" -> zero arguments */
   }
   else
   {
      if( nargs == cap)
      {
         cap   = cap ? cap * 2 : 4;
         grown = _mulle_cpp_alloc_token_mem( cpp, cap * sizeof( *grown), sizeof( void *));
         if( nargs)
            memcpy( grown, args, nargs * sizeof( *grown));
         args = grown;
      }
      args[ nargs].tokens = cur;
      args[ nargs].n      = ncur;
      _mulle_cpp_trim_arg( &args[ nargs].tokens, &args[ nargs].n);
      nargs++;
   }

   *argsp = args;
   return( (int) nargs);
}


static int   _mulle_cpp_out_add( struct mulle_cpp *cpp,
                                struct mulle_cpp_token ***outp,
                                size_t *np, size_t *capp,
                                struct mulle_cpp_token *t)
{
   struct mulle_cpp_token   **g;
   size_t                   nc;

   if( *np == *capp)
   {
      nc = *capp ? *capp * 2 : 16;
      g  = _mulle_cpp_alloc_token_mem( cpp, nc * sizeof( *g), sizeof( void *));
      if( *np)
         memcpy( g, *outp, *np * sizeof( *g));
      *outp = g;
      *capp = nc;
   }
   (*outp)[ (*np)++] = t;
   return( 1);
}


/*
 * True when the invocation supplied variable arguments.  `f(x)` for a
 * variadic macro counts as having arguments, `f()` and a trailing empty
 * argument do not (C23 6.10.4.1).
 */
static int   _mulle_cpp_has_va_args( struct mulle_cpp_macro *macro,
                                     struct mulle_cpp_arg *args, int nargs)
{
   int   n;

   n = nargs;
   while( n > (int) macro->nparams && ! args[ n - 1].n)
      n--;
   return( n > (int) macro->nparams);
}


/*
 * Expand `__VA_OPT__( content)` in a variadic macro body: content when the
 * invocation supplied variable arguments, nothing when it did not (C23
 * 6.10.4.1p5).  The content is copied unsubstituted; #, ## and parameters
 * inside it are handled by the normal substitution pass afterwards.
 * *outn is left at (size_t) -1 when the body has no __VA_OPT__.
 */
static struct mulle_cpp_token  **
   _mulle_cpp_expand_va_opt( struct mulle_cpp *cpp,
                             struct mulle_cpp_macro *macro,
                             struct mulle_cpp_arg *args, int nargs,
                             size_t *outn)
{
   struct mulle_cpp_token   **out;
   size_t                   nout;
   size_t                   cap;
   size_t                   i;
   size_t                   j;
   size_t                   k;
   size_t                   resume;
   size_t                   depth;
   int                      found;

   *outn = (size_t) -1;
   out   = NULL;
   nout  = 0;
   cap   = 0;
   found = 0;

   for( i = 0; i < macro->nbody; i++)
   {
      if( _mulle_cpp_token_text_is( macro->body[ i], "__VA_OPT__"))
      {
         j = i + 1;
         while( j < macro->nbody && mulle_cpp_token_is_space( macro->body[ j]))
            j++;
         if( j < macro->nbody &&
             _mulle_cpp_token_text_is( macro->body[ j], "("))
         {
            int   keep;

            found = 1;
            keep  = _mulle_cpp_has_va_args( macro, args, nargs);
            depth = 1;
            for( k = j + 1; k < macro->nbody; k++)
            {
               if( _mulle_cpp_token_text_is( macro->body[ k], ")"))
               {
                  depth--;
                  if( ! depth)
                     break;
               }
               if( keep &&
                   ! _mulle_cpp_out_add( cpp, &out, &nout, &cap,
                                         macro->body[ k]))
                  return( NULL);
               if( _mulle_cpp_token_text_is( macro->body[ k], "("))
                  depth++;
            }
            resume = k;
            if( ! keep)
            {
               /*
                * A __VA_OPT__ that expanded to nothing is a placemarker, so
                * a neighbouring ## pastes with nothing. When only one side
                * has a ##, drop that ##: `X ## __VA_OPT__( _) ()` is `X ()`
                * and `__VA_OPT__( _) ## Y` is `Y`. With a ## on both sides
                * the pair is left in place and _mulle_cpp_substitute pastes
                * the outer operands together (see `a ## ## b` there).
                * Keeping the ## made it paste with the token after the
                * vanished operand, which dropped `(` from
                * `MULLE_C_HAS_ARGS_ ## __VA_OPT__( 1) ()`.
                */
               size_t   prev;
               size_t   next;
               int      prev_paste;
               int      next_paste;

               prev = i;
               while( prev > 0 &&
                      mulle_cpp_token_is_space( macro->body[ prev - 1]))
                  prev--;
               prev_paste = prev > 0 &&
                            _mulle_cpp_token_text_is( macro->body[ prev - 1],
                                                      "##");

               next = k + 1;
               while( next < macro->nbody &&
                      mulle_cpp_token_is_space( macro->body[ next]))
                  next++;
               next_paste = next < macro->nbody &&
                            _mulle_cpp_token_text_is( macro->body[ next],
                                                      "##");

               if( prev_paste && ! next_paste)
               {
                  while( nout && mulle_cpp_token_is_space( out[ nout - 1]))
                     nout--;
                  if( nout)
                     nout--;
               }
               else if( next_paste && ! prev_paste)
                  resume = next;
            }
            i = resume;
            continue;
         }
      }
      if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap, macro->body[ i]))
         return( NULL);
   }

   if( ! found)
      return( NULL);
   *outn = nout;
   return( out);
}


/*
 * Substitute macro parameters into the body, producing a token array to be
 * pushed for rescanning. Handles # (stringize), ## (paste), parameter
 * substitution, __VA_ARGS__ and __VA_OPT__.
 */
static struct mulle_cpp_token  **
   _mulle_cpp_substitute( struct mulle_cpp *cpp, struct mulle_cpp_macro *macro,
                         struct mulle_cpp_arg *args, int nargs,
                         size_t *outn)
{
   struct mulle_cpp_token   **out;
   struct mulle_cpp_token   *t;
   struct mulle_cpp_token   **body;
   struct mulle_cpp_token   **expanded;
   size_t                   nbody;
   struct mulle_cpp_token   *nt;
   struct mulle_cpp_token   *last;
   size_t                   nout;
   size_t                   cap;
   size_t                   i;
   size_t                   j;
   size_t                   jj;
   int                      idx;
   int                      ridx;

   out   = NULL;
   nout  = 0;
   cap   = 0;
   last  = NULL;

   /* (size_t)-1 marks an allocation failure; a legitimate empty replacement
    * list returns 0 with a NULL array */
   *outn = (size_t) -1;

   body  = macro->body;
   nbody = macro->nbody;

   /*
    * `__VA_OPT__( content)` is resolved before substituting: it stands for
    * content when the invocation has variable arguments and for nothing when
    * it has none.  Resolving it here (and not while copying the body) lets a
    * neighbouring ## paste with the result, as in `_PREFIX_ ## __VA_OPT__(X)`.
    */
   if( macro->is_variadic)
   {
      size_t   expanded_n;

      expanded_n = (size_t) -1;
      expanded   = _mulle_cpp_expand_va_opt( cpp, macro, args, nargs,
                                             &expanded_n);
      if( expanded_n != (size_t) -1)
      {
         body  = expanded;      /* NULL when the whole body vanished */
         nbody = expanded_n;
      }
   }

   for( i = 0; i < nbody; i++)
   {
      t = body[ i ];

      /* stringize: # param */
      if( cpp->dialect.allow_hash_operators &&
          _mulle_cpp_token_text_is( t, "#"))
      {
         jj = i + 1;
         while( jj < nbody && mulle_cpp_token_is_space( body[ jj]))
            jj++;
         if( jj < nbody)
         {
            if( _mulle_cpp_is_variadic_ident( macro, body[ jj]))
            {
               struct mulle_cpp_token   **vt;
               size_t                   vn;
               size_t                   vcap;
               size_t                   va;

               vt   = NULL;
               vn   = 0;
               vcap = 0;
               for( va = (size_t) macro->nparams; va < (size_t) nargs; va++)
               {
                  size_t   k;

                  if( va > (size_t) macro->nparams)
                  {
                     nt = _mulle_cpp_new_token_bytes( cpp, ",", 1,
                                                     mulle_cpp_token_operator,
                                                     mulle_cpp_lexer_comma);
                     if( ! nt || ! _mulle_cpp_out_add( cpp, &vt, &vn, &vcap, nt))
                        return( NULL);
                  }
                  for( k = 0; k < args[ va].n; k++)
                     if( ! _mulle_cpp_out_add( cpp, &vt, &vn, &vcap,
                                              args[ va].tokens[ k]))
                        return( NULL);
               }
               nt = _mulle_cpp_stringize( cpp, vt, vn);
               if( ! nt || ! _mulle_cpp_out_add( cpp, &out, &nout, &cap, nt))
                  return( NULL);
               last = nt;
               i    = jj;
               continue;
            }

            idx = _mulle_cpp_arg_index( macro, body[ jj]);
            if( idx >= 0 && idx < nargs)
            {
               nt = _mulle_cpp_stringize( cpp, args[ idx].tokens,
                                         args[ idx].n);
               if( ! nt || ! _mulle_cpp_out_add( cpp, &out, &nout, &cap, nt))
                  return( NULL);
               last = nt;
               i    = jj;
               continue;
            }
         }
      }

      /* paste: previous ## next */
      if( cpp->dialect.allow_hash_operators &&
          _mulle_cpp_token_text_is( t, "##"))
      {
         /* whitespace around ## is not significant; drop trailing space */
         while( nout && mulle_cpp_token_is_space( out[ nout - 1]))
            nout--;
         if( nout)
            last = out[ nout - 1];
         else
            last = NULL;

         jj = i + 1;
         while( jj < nbody && mulle_cpp_token_is_space( body[ jj]))
            jj++;
         if( jj >= nbody)
            continue;

         /*
          * `a ## ## b`: the operand between the two pastes vanished (a
          * __VA_OPT__ that expanded to nothing leaves its neighbouring ##
          * behind).  Clang treats it as a placemarker paste, so `a` stays
          * as it is and the second ## pastes it with `b`.  Without this the
          * left operand was dropped, which turned
          * `_MULLE_C_IS_ ## __VA_OPT__( NON_) ## EMPTY` into a bare `EMPTY`.
          */
         if( _mulle_cpp_token_text_is( body[ jj], "##"))
            continue;   /* leave `i` on this ##: the next pass pastes with b */

         ridx = _mulle_cpp_arg_index( macro, body[ jj]);
         /*
          * `a ## <empty>` is `a` (C11 6.10.3.3): an empty argument pastes
          * nothing. Without this, the literal branch below pasted the
          * *parameter name*: `__CONCAT(acos,)` came out as `acosy`, taking
          * the `y` from `#define __CONCAT(x,y) x ## y`. Every paste in
          * glibc's bits/math-vector.h got that extra character, so the
          * results named macros that do not exist (`__DECL_SIMD_acosy`).
          */
         if( ridx >= 0 && ridx < nargs && ! args[ ridx].n)
         {
            i = jj;
            continue;
         }

         if( ! last)
         {
            /* `<empty> ## b` is `b`: with nothing on the left, b stands */
            if( ridx >= 0 && ridx < nargs)
            {
               for( j = 0; j < args[ ridx].n; j++)
               {
                  if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap,
                                           args[ ridx].tokens[ j]))
                     return( NULL);
                  last = args[ ridx].tokens[ j];
               }
            }
            else
            {
               if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap,
                                         body[ jj]))
                  return( NULL);
               last = body[ jj];
            }
            i = jj;
            continue;
         }

         if( ridx >= 0 && ridx < nargs && args[ ridx].n)
         {
            nt = _mulle_cpp_paste( cpp, last, args[ ridx].tokens[ 0]);
            if( nt)
            {
               out[ nout - 1] = nt;
               last           = nt;
            }
            for( j = 1; j < args[ ridx].n; j++)
            {
               if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap,
                                        args[ ridx].tokens[ j]))
                  return( NULL);
               last = args[ ridx].tokens[ j];
            }
         }
         else if( _mulle_cpp_is_variadic_ident( macro, body[ jj]))
         {
            if( nargs > (int) macro->nparams)
            {
               size_t   k;
               size_t   first;

               first = (size_t) macro->nparams;
               if( args[ first].n)
               {
                  /*
                   * GNU `, ##__VA_ARGS__` keeps the comma when the variable
                   * arguments are present. It is not a paste: pasting the
                   * comma with the first argument makes one `,1234` token,
                   * which the parser then cannot recognize as a separator.
                   * Only the empty case below removes the comma.
                   */
                  k = 0;
                  if( ! (last && _mulle_cpp_token_text_is( last, ",")))
                  {
                     nt = _mulle_cpp_paste( cpp, last, args[ first].tokens[ 0]);
                     if( nt)
                     {
                        out[ nout - 1] = nt;
                        last           = nt;
                        k              = 1;
                     }
                  }
                  for( ; k < args[ first].n; k++)
                  {
                     if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap,
                                              args[ first].tokens[ k]))
                        return( NULL);
                     last = args[ first].tokens[ k];
                  }
               }
               for( j = first + 1; j < (size_t) nargs; j++)
               {
                  nt = _mulle_cpp_new_token_bytes( cpp, ",", 1,
                                                  mulle_cpp_token_operator,
                                                  mulle_cpp_lexer_comma);
                  if( nt && ! _mulle_cpp_out_add( cpp, &out, &nout, &cap, nt))
                     return( NULL);
                  for( k = 0; k < args[ j].n; k++)
                  {
                     if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap,
                                              args[ j].tokens[ k]))
                        return( NULL);
                     last = args[ j].tokens[ k];
                  }
               }
            }
            else
            {
               /* GNU extension: ", ##__VA_ARGS__" drops the comma when empty */
               if( nout && _mulle_cpp_token_text_is( out[ nout - 1], ","))
                  nout--;
               while( nout && mulle_cpp_token_is_space( out[ nout - 1]))
                  nout--;
               while( jj + 1 < nbody &&
                      mulle_cpp_token_is_space( body[ jj + 1]))
                  jj++;
            }
         }
         else
         {
            nt = _mulle_cpp_paste( cpp, last, body[ jj]);
            if( nt)
            {
               out[ nout - 1] = nt;
               last           = nt;
            }
         }
         i = jj;
         continue;
      }

      idx = _mulle_cpp_arg_index( macro, t);
      if( idx >= 0 && idx < nargs)
      {
         for( j = 0; j < args[ idx].n; j++)
         {
            if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap,
                                     args[ idx].tokens[ j]))
               return( NULL);
            last = args[ idx].tokens[ j];
         }
         continue;
      }

      if( _mulle_cpp_is_variadic_ident( macro, t))
      {
         for( j = (size_t) macro->nparams; j < (size_t) nargs; j++)
         {
            size_t   k;

            for( k = 0; k < args[ j].n; k++)
            {
               if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap,
                                        args[ j].tokens[ k]))
                  return( NULL);
               last = args[ j].tokens[ k];
            }
            if( j + 1 < (size_t) nargs)
            {
               nt = _mulle_cpp_new_token_bytes( cpp, ",", 1,
                                               mulle_cpp_token_operator,
                                               mulle_cpp_lexer_comma);
               if( ! nt || ! _mulle_cpp_out_add( cpp, &out, &nout, &cap, nt))
                  return( NULL);
               last = nt;
            }
         }
         continue;
      }

      if( ! _mulle_cpp_out_add( cpp, &out, &nout, &cap, t))
         return( NULL);
      last = t;
   }

   *outn = nout;
   return( out);
}


/*
 * Try to expand `token` (an identifier naming `macro`). Returns 1 if an
 * expansion frame was pushed, 0 if the token should be emitted as-is.
 */
static struct mulle_cpp_token  **
   _mulle_cpp_prescan( struct mulle_cpp *cpp,
                      struct mulle_cpp_token **tokens, size_t n,
                      struct mulle_cpp_token *site, size_t *outn);


/*
 * Mark which parameters are operands of # or ## in the macro body. Such
 * arguments are substituted unexpanded; all others are prescanned.
 */
static void   _mulle_cpp_raw_params( struct mulle_cpp_macro *macro,
                                    char *raw)
{
   size_t   i;
   int      idx;
   int      next;

   for( i = 0; i < macro->nparams; i++)
      raw[ i] = 0;

   for( i = 0; i < macro->nbody; i++)
   {
      if( _mulle_cpp_token_text_is( macro->body[ i], "#"))
      {
         next = 1;
         while( i + 1 < macro->nbody)
         {
            i++;
            if( mulle_cpp_token_is_space( macro->body[ i]))
               continue;
            if( next)
            {
               idx = _mulle_cpp_arg_index( macro, macro->body[ i]);
               if( idx >= 0 && idx < (int) macro->nparams)
                  raw[ idx] = 1;
               break;
            }
         }
      }
      else if( _mulle_cpp_token_text_is( macro->body[ i], "##"))
      {
         size_t   k;

         /* operand before */
         k = i;
         while( k > 0)
         {
            k--;
            if( mulle_cpp_token_is_space( macro->body[ k]))
               continue;
            idx = _mulle_cpp_arg_index( macro, macro->body[ k]);
            if( idx >= 0 && idx < (int) macro->nparams)
               raw[ idx] = 1;
            break;
         }
         /* operand after */
         k = i + 1;
         while( k < macro->nbody)
         {
            if( mulle_cpp_token_is_space( macro->body[ k]))
            {
               k++;
               continue;
            }
            idx = _mulle_cpp_arg_index( macro, macro->body[ k]);
            if( idx >= 0 && idx < (int) macro->nparams)
               raw[ idx] = 1;
            break;
         }
      }
   }
}


static struct mulle_cpp_arg  *
   _mulle_cpp_prescan_args( struct mulle_cpp *cpp,
                           struct mulle_cpp_macro *macro,
                           struct mulle_cpp_arg *args, int nargs,
                           struct mulle_cpp_token *site)
{
   struct mulle_cpp_arg   *out;
   char                   *raw;
   size_t                 outn;
   int                    i;

   /*
    * A macro with only `...` has no named parameter, so nothing can be raw,
    * but its variable arguments still must be expanded before substitution
    * (C11 6.10.3.1).  Returning early here made `#define E(...) __VA_ARGS__`
    * substitute the argument unexpanded, so `E( E( x))` rescanned the inner
    * E inside E's own frame and blue-painted it for good.
    */
   if( ! nargs)
      return( args);

   if( ! macro->nparams)
      raw = NULL;
   else
   {
      raw = _mulle_cpp_alloc_token_mem( cpp, macro->nparams, 1);
      _mulle_cpp_raw_params( macro, raw);
   }

   out = _mulle_cpp_alloc_token_mem( cpp, (size_t) nargs * sizeof( *out), sizeof( void *));
   memcpy( out, args, (size_t) nargs * sizeof( *out));

   for( i = 0; i < nargs; i++)
   {
      if( ( i < (int) macro->nparams && raw[ i]) || ! args[ i].n)
         continue;
      out[ i].tokens = _mulle_cpp_prescan( cpp, args[ i].tokens, args[ i].n,
                                          site, &outn);
      out[ i].n      = outn;
   }
   return( out);
}


static int   _mulle_cpp_expand_macro( struct mulle_cpp *cpp,
                                     struct mulle_cpp_token *token,
                                     struct mulle_cpp_macro *macro)
{
   struct mulle_cpp_arg     *args;
   struct mulle_cpp_token   **out;
   struct mulle_cpp_token   *t;
   size_t                   outn;
   size_t                   i;
   size_t                   close_line;
   int                      nargs;
   int                      rval;

   if( ! macro->is_function)
   {
      if( macro->expanding)
         return( 0);
      _mulle_cpp_push_expansion( cpp, macro, macro->body, macro->nbody, token);
      return( 1);
   }

   if( macro->expanding)
      return( 0);

   /* look ahead for '(' allowing whitespace in between */
   {
      struct mulle_cpp_token   **look;
      size_t                   nlook;
      size_t                   cap;
      int                      is_call;

      look   = NULL;
      nlook  = 0;
      cap    = 0;
      is_call = 0;

      for( ;;)
      {
         rval = _mulle_cpp_next_unexpanded( cpp, &t);
         if( rval != mulle_cpp_ok)
            break;

         if( nlook == cap)
         {
            struct mulle_cpp_token   **g;
            size_t                   nc;
            nc = cap ? cap * 2 : 8;
            g  = _mulle_cpp_alloc_token_mem( cpp, nc * sizeof( *g), sizeof( void *));
            if( nlook)
               memcpy( g, look, nlook * sizeof( *g));
            look = g;
            cap  = nc;
         }
         look[ nlook++] = t;

         if( mulle_cpp_token_is_space( t) ||
             mulle_cpp_token_is_newline( t) ||
             t->code == mulle_cpp_lexer_eol_comment ||
             t->code == mulle_cpp_lexer_multiline_comment)
            continue;

         is_call = _mulle_cpp_token_text_is( t, "(");
         break;
      }

      if( ! is_call)
      {
         /* not an invocation: re-emit the lookahead tokens */
         for( i = nlook; i > 0; i--)
            _mulle_cpp_pushback_token( cpp, look[ i - 1]);
         return( 0);
      }

      /* '(' is the last lookahead token and is now consumed */
      nargs = _mulle_cpp_collect_args( cpp, &args, &close_line);
      if( nargs < 0)
         return( 0);

      /* "F()" with a parameter is a single empty argument, not zero args */
      if( nargs == 0 && macro->nparams > 0)
      {
         args = _mulle_cpp_alloc_token_mem( cpp, sizeof( *args), sizeof( void *));
         args[ 0].tokens = NULL;
         args[ 0].n      = 0;
         nargs           = 1;
      }

      /*
       * Without parameters, "F( )" is an empty argument list, not one
       * whitespace argument (C11 6.10.3p4).  The mulle-c11 macro machinery
       * invokes zero-parameter indirection macros exactly like that.
       */
      if( nargs == 1 && macro->nparams == 0)
      {
         size_t   k;
         int      only_space;

         only_space = 1;
         for( k = 0; k < args[ 0].n; k++)
            if( ! mulle_cpp_token_is_space( args[ 0].tokens[ k]) &&
                ! mulle_cpp_token_is_newline( args[ 0].tokens[ k]))
            {
               only_space = 0;
               break;
            }
         if( only_space)
            nargs = 0;
      }

      args = _mulle_cpp_prescan_args( cpp, macro, args, nargs, token);

      out = _mulle_cpp_substitute( cpp, macro, args, nargs, &outn);
      if( outn == (size_t) -1)
         return( 0);

      /* C11 6.10.3p4 / GLSL ES 1.00: the argument count must match the
       * parameter count; GCC hard-errors in both directions. */
      /*
       * A macro without parameters ignores an argument list that survives the
       * pre-expansion of its arguments.  The mulle-c11 indirection macros feed
       * `INDIRECT()` a placemarker produced by a vanished __VA_OPT__, and
       * mulle-clang accepts that (the body cannot use the arguments anyway).
       */
      if( ! macro->is_variadic && macro->nparams &&
          nargs != (int) macro->nparams)
      {
         mulle_sprintf_do( message,
                           "macro \"%s\" passed %d arguments, but takes %u",
                           macro->name, nargs, (unsigned int) macro->nparams)
         {
            _mulle_cpp_error( cpp, token->line, message);
         }
      }

      /* push even on a mismatch: the invocation is consumed, so the macro
       * name must not leak (an empty replacement list expands to nothing).
       *
       * GLSL ES 1.00 (as clang does for C) resolves a __LINE__ in a
       * replacement list against the line the list is rescanned on - the
       * closing parenthesis - not against the line of the macro name that C11
       * and GCC use. Overlay that line on the site just for the frame. */
      {
         struct mulle_cpp_token   site;
         struct mulle_cpp_token   *sp;

         sp = token;
         if( close_line && _mulle_cpp_dialect_is_glsl( &cpp->dialect))
         {
            site      = *token;
            site.line = close_line;
            sp        = &site;
         }
         _mulle_cpp_push_expansion( cpp, macro, out, outn, sp);
      }
      return( 1);
   }
}


/* Wrap expand_macro so that tokens pulled while gathering lookahead/arguments
 * are never written into the reuse slot (they are retained across the call). */
static int   _mulle_cpp_expand_macro_busy( struct mulle_cpp *cpp,
                                          struct mulle_cpp_token *token,
                                          struct mulle_cpp_macro *macro)
{
   int   rval;

   cpp->busy++;
   _mulle_cpp_update_can_reuse( cpp);
   rval = _mulle_cpp_expand_macro( cpp, token, macro);
   cpp->busy--;
   _mulle_cpp_update_can_reuse( cpp);
   return( rval);
}


/*
 * Compare a known-length identifier against a literal of known length.
 * Both magic names are exactly 8 characters long, so a length check alone
 * rejects virtually every identifier before we touch its bytes. A short
 * hand-rolled loop beats a general strcmp that goes to AVX setup for an
 * 8 byte compare. `lit` must be a string literal; its size-1 is the length.
 */
static inline int   _mulle_cpp_ident_equals( const char *name,
                                            size_t n,
                                            const char *lit,
                                            size_t litlen)
{
   size_t   i;

   if( n != litlen)
      return( 0);
   for( i = 0; i < n; i++)
      if( name[ i] != lit[ i])
         return( 0);
   return( 1);
}


static struct mulle_cpp_token   *
   _mulle_cpp_magic_token( struct mulle_cpp *cpp,
                          struct mulle_cpp_token *t,
                          const char *name,
                          size_t n)
{
   struct mulle_cpp_token   *result;
   size_t                   len;

   /* fast reject: magic names start with '_' and have a known length */
   if( name[ 0] != '_' || (n != 8 && n != 11))
      return( NULL);

   if( _mulle_cpp_ident_equals( name, n, "__FILE__", 8))
   {
      const char   *file;

      /* GLSL ES 1.00 makes __FILE__ a decimal integer: the #line source
       * string number (0 when no #line named one). */
      if( _mulle_cpp_dialect_is_glsl( &cpp->dialect))
      {
         mulle_sprintf_do( number, "%ld",
                           cpp->source ? cpp->source->source_string : 0L)
         {
            result = _mulle_cpp_new_token_bytes( cpp, number, strlen( number),
                                                mulle_cpp_token_number,
                                                mulle_cpp_lexer_number);
         }

         if( result)
         {
            result->line = t->line;
            result->file = t->file;
         }
         return( result);
      }

      file = t->file;
      if( ! file)
      {
         file = "<input>";
         if( cpp->source)
            file = cpp->source->line_file ? cpp->source->line_file
                                          : cpp->source->name;
         if( ! file)
            file = "<input>";
      }

      /* quote the filename, no fixed size limit; the buffer self-destructs */
      mulle_buffer_do( buffer)
      {
         mulle_buffer_add_char( buffer, '"');
         mulle_buffer_add_string( buffer, file);
         mulle_buffer_add_char( buffer, '"');

         len = mulle_buffer_get_length( buffer);
         result = _mulle_cpp_new_token_bytes( cpp,
                                             mulle_buffer_get_bytes( buffer),
                                             len,
                                             mulle_cpp_token_string,
                                             mulle_cpp_lexer_string);
         break;
      }
      if( result)
      {
         result->line = t->line;
         result->file = t->file;
      }
      return( result);
   }

   if( _mulle_cpp_ident_equals( name, n, "__LINE__", 8))
   {
      mulle_sprintf_do( line, "%lu", (unsigned long) t->line)
      {
         result = _mulle_cpp_new_token_bytes( cpp, line, strlen( line),
                                              mulle_cpp_token_number,
                                              mulle_cpp_lexer_number);
      }

      if( result)
      {
         result->line = t->line;
         result->file = t->file;
      }
      return( result);
   }

   if( _mulle_cpp_ident_equals( name, n, "__COUNTER__", 11))
   {
      mulle_sprintf_do( counter, "%lu", (unsigned long) cpp->counter++)
      {
         result = _mulle_cpp_new_token_bytes( cpp, counter, strlen( counter),
                                              mulle_cpp_token_number,
                                              mulle_cpp_lexer_number);
      }

      if( result)
      {
         result->line = t->line;
         result->file = t->file;
      }
      return( result);
   }

   return( NULL);
}


int   _mulle_cpp_next_token( struct mulle_cpp *cpp,
                             struct mulle_cpp_token **token)
{
   struct mulle_cpp_expansion   *frame;
   struct mulle_cpp_token       *t;
   struct mulle_cpp_token       *magic;
   struct mulle_cpp_macro       *macro;
   char                         buf[ 256];
   const char                   *name;
   size_t                       n;
   int                          rval;

   *token = NULL;

   /* In reclaim mode the ephemeral token arena is recycled between top-level
    * tokens. can_reuse is true exactly when nothing still references it. */
   if( cpp->can_reuse && cpp->token_arena_dirty)
   {
      _mulle_arena_rewind( &cpp->token_arena);
      cpp->token_arena_dirty = 0;
   }

   for( ;;)
   {
      frame = cpp->expansion;
      /*
       * A token that invocation lookahead read ahead was consumed from the
       * current position, so it belongs before whatever the frames still
       * hold.  Ignoring it here let it survive a prescan boundary: the
       * sentinel frame reported end-of-frame first and the stray token was
       * emitted to the caller (a `MULLE_C_EMPTY` escaping
       * `MULLE_C_EAT( MULLE_C_OBSTRUCT( ...) ())`).
       */
      if( frame && ! cpp->npushback)
      {
         if( frame->i < frame->n)
         {
            t = frame->tokens[ frame->i++];
            /* A replacement list is replayed at the invocation site, so its
             * tokens report the site's line and file. A prescan frame
             * (macro == NULL) instead carries an argument or a #line operand,
             * whose tokens must keep the location they were written at: a
             * __LINE__ in a macro argument is the argument's line, not the
             * invocation's (C11 6.10.3.1). */
            if( frame->macro && (frame->line || frame->file))
            {
               t->line = frame->line;
               t->file = frame->file;
            }
            if( mulle_cpp_token_is_identifier( t))
            {
               name  = _mulle_cpp_token_span( t, buf, sizeof( buf), &n);
               /* magic names have a known length: reject everything else
                * here instead of paying for the call */
               magic = NULL;
               if( (n == 8 || n == 11) && name[ 0] == '_')
                  magic = _mulle_cpp_magic_token( cpp, t, name, n);
               if( magic)
               {
                  *token = magic;
                  return( mulle_cpp_ok);
               }
               macro = _mulle_cpp_find_macro_hash_len( cpp, name, n,
                                    _mulle_cpp_macro_hash_len( name, n));
               if( macro && ! (t->flags & MULLE_CPP_TOKEN_NO_EXPAND))
               {
                  if( ! macro->expanding)
                  {
                     if( _mulle_cpp_expand_macro_busy( cpp, t, macro))
                        continue;
                  }
                  else
                  {
                     /* blue-painted: stay unexpanded across frame boundaries */
                     t = _mulle_cpp_paint_token( cpp, t);
                     if( ! t)
                        return( mulle_cpp_error);
                  }
               }
            }
            *token = t;
            return( mulle_cpp_ok);
         }

         macro = frame->macro;
         cpp->expansion = frame->next;
         _mulle_cpp_update_can_reuse( cpp);
         if( macro && macro->expanding)
            macro->expanding--;
         if( frame == cpp->prescan_stop)
            return( mulle_cpp_eof);
         continue;
      }

      rval = _mulle_cpp_next_raw_token( cpp, &t);
      if( rval != mulle_cpp_ok)
         return( rval);

      if( mulle_cpp_token_is_identifier( t))
      {
         name  = _mulle_cpp_token_span( t, buf, sizeof( buf), &n);
         magic = NULL;
         if( (n == 8 || n == 11) && name[ 0] == '_')
            magic = _mulle_cpp_magic_token( cpp, t, name, n);
         if( magic)
         {
            *token = magic;
            return( mulle_cpp_ok);
         }
         macro = _mulle_cpp_find_macro_hash_len( cpp, name, n, cpp->id_hash);
         if( macro && ! (t->flags & MULLE_CPP_TOKEN_NO_EXPAND))
         {
            if( ! macro->expanding)
            {
               if( _mulle_cpp_expand_macro_busy( cpp, t, macro))
                  continue;
            }
            else
            {
               /* blue-painted: stay unexpanded across frame boundaries */
               t = _mulle_cpp_paint_token( cpp, t);
               if( ! t)
                  return( mulle_cpp_error);
            }
         }
      }

      *token = t;
      return( mulle_cpp_ok);
   }
}


/*
 * Expand a macro argument fully (C11 6.10.3.1 "argument prescan"). The tokens
 * are pushed as a sentinel expansion frame and pulled back through the normal
 * rescan path until the frame is exhausted. Returns an arena-owned array.
 */
static struct mulle_cpp_token  **
   _mulle_cpp_prescan( struct mulle_cpp *cpp,
                      struct mulle_cpp_token **tokens, size_t n,
                      struct mulle_cpp_token *site, size_t *outn)
{
   struct mulle_cpp_expansion   *frame;
   struct mulle_cpp_expansion   *saved_stop;
   struct mulle_cpp_token       **out;
   struct mulle_cpp_token       *t;
   size_t                       cap;
   size_t                       count;
   int                          rval;

   out   = NULL;
   count = 0;
   cap   = 0;

   if( ! n)
   {
      *outn = 0;
      return( NULL);
   }

   _mulle_cpp_push_expansion( cpp, NULL, tokens, n, site);
   frame = cpp->expansion;
   saved_stop        = cpp->prescan_stop;
   cpp->prescan_stop = frame;

   for( ;;)
   {
      rval = _mulle_cpp_next_token( cpp, &t);
      if( rval != mulle_cpp_ok)
         break;
      if( ! _mulle_cpp_out_add( cpp, &out, &count, &cap, t))
         break;
   }

   cpp->prescan_stop = saved_stop;
   *outn = count;
   return( out);
}



size_t   mulle_cpp_token_get_length( struct mulle_cpp_token *token)
{
   size_t   i;
   size_t   length;
   size_t   nranges;
   struct mulle_cpp_lexer_range   *range;

   if( ! token)
      return( 0);

   nranges = mulle_cpp_token_get_nranges( token);
   length  = 0;
   for( i = 0; i < nranges; i++)
   {
      range = mulle_cpp_token_get_range( token, i);
      length += (size_t) (range->end - range->start);
   }
   return( length);
}


size_t   mulle_cpp_token_get_bytes( struct mulle_cpp_token *token,
                                    char *dst, size_t max)
{
   size_t          i;
   size_t          n;
   size_t          len;
   size_t          nranges;
   struct mulle_cpp_lexer_range   *range;

   if( ! token || ! dst || ! max)
      return( 0);

   nranges = mulle_cpp_token_get_nranges( token);
   n = 0;
   for( i = 0; i < nranges && n < max; i++)
   {
      range = mulle_cpp_token_get_range( token, i);
      len   = (size_t) (range->end - range->start);
      if( len > max - n)
         len = max - n;
      memcpy( &dst[ n], range->start, len);
      n += len;
   }
   return( n);
}
