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

#include <stdlib.h>
#include <string.h>

struct mulle_cpp_source
{
   struct mulle_cpp_source   *next;
   struct lexer              lexer;
   const char                *name;
   int                       is_root;
};

struct mulle_cpp
{
   struct mulle_cpp_dialect       dialect;
   struct mulle_cpp_callbacks     callbacks;
   struct mulle_cpp_token_layout  token_layout;
   struct mulle_arena             arena;
   struct mulle_cpp_source        *source;    /* top of stack */
};


static enum mulle_cpp_token_kind
   mulle_cpp_token_kind_for_code( lexer_code_t code)
{
   if( lexer_code_is_eof( code))
      return( mulle_cpp_token_eof);
   if( lexer_code_is_newline( code))
      return( mulle_cpp_token_newline);
   if( lexer_code_is_space( code))
      return( mulle_cpp_token_whitespace);
   if( lexer_code_is_identifier( code))
      return( mulle_cpp_token_identifier);
   if( lexer_code_is_number( code) || lexer_code_is_numeric_constant( code))
      return( mulle_cpp_token_number);
   if( lexer_code_is_string( code) || lexer_code_is_lozenge_string( code))
      return( mulle_cpp_token_string);
   if( code == lexer_characters)
      return( mulle_cpp_token_characters);
   if( code == lexer_cpp)
      return( mulle_cpp_token_directive);
   if( lexer_code_is_operator( code) || lexer_code_is_normal( code))
      return( mulle_cpp_token_operator);
   return( mulle_cpp_token_unknown);
}


struct mulle_cpp   *mulle_cpp_create( struct mulle_cpp_config config)
{
   struct mulle_cpp   *cpp;

   cpp = calloc( 1, sizeof( *cpp));
   if( ! cpp)
      return( NULL);

   cpp->dialect      = config.dialect;
   cpp->callbacks    = config.callbacks;
   cpp->token_layout = config.token_layout;
   if( ! cpp->token_layout.alignment)
      cpp->token_layout.alignment = sizeof( void *);

   _mulle_arena_init( &cpp->arena, config.arena_pagesize, NULL);
   return( cpp);
}


struct mulle_arena   *mulle_cpp_get_arena( struct mulle_cpp *cpp)
{
   return( cpp ? &cpp->arena : NULL);
}


void   *mulle_cpp_alloc( struct mulle_cpp *cpp,
                         size_t size,
                         unsigned int alignment)
{
   if( ! cpp || ! size)
      return( NULL);
   if( ! alignment)
      alignment = sizeof( void *);
   return( _mulle_arena_alloc( &cpp->arena, size, alignment));
}


static void   mulle_cpp_source_free( struct mulle_cpp_source *source)
{
   if( ! source)
      return;
   lexer_done( &source->lexer);
   free( source);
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
      mulle_cpp_source_free( source);
   }
   _mulle_arena_done( &cpp->arena);
   free( cpp);
}


int   mulle_cpp_push_source( struct mulle_cpp *cpp,
                             const char *name,
                             const void *bytes,
                             size_t length)
{
   struct mulle_cpp_source   *source;

   if( ! cpp || ! bytes)
      return( mulle_cpp_error);

   source = calloc( 1, sizeof( *source));
   if( ! source)
      return( mulle_cpp_error);

   source->name     = name;
   source->is_root  = (cpp->source == NULL);
   source->next     = cpp->source;
   lexer_init( &source->lexer, (char *) bytes, length);
   cpp->source = source;
   return( mulle_cpp_ok);
}


int   mulle_cpp_pop_source( struct mulle_cpp *cpp)
{
   struct mulle_cpp_source   *source;

   if( ! cpp || ! cpp->source)
      return( mulle_cpp_error);

   source      = cpp->source;
   cpp->source = source->next;
   mulle_cpp_source_free( source);
   return( mulle_cpp_ok);
}


/*
 * Allocate a token payload from the arena, reserving `frontspace` bytes in
 * front of it for the host's metadata (e.g. an Objective-C object header).
 * The returned pointer is the payload (== object) pointer.
 */
static struct mulle_cpp_token  *
   mulle_cpp_alloc_token( struct mulle_cpp *cpp)
{
   struct mulle_cpp_token_layout   *layout;
   struct mulle_cpp_token          *token;
   unsigned int                    alignment;
   size_t                          frontspace;
   size_t                          total;
   char                            *base;

   layout    = &cpp->token_layout;
   alignment = (unsigned int) layout->alignment;
   if( ! alignment)
      alignment = sizeof( void *);

   /* keep the payload aligned: frontspace must be a multiple of alignment */
   frontspace = (layout->frontspace + alignment - 1) & ~(size_t) (alignment - 1);
   total      = frontspace + sizeof( struct mulle_cpp_token);

   base = _mulle_arena_calloc( &cpp->arena, total, alignment);
   if( ! base)
      return( NULL);

   token = (struct mulle_cpp_token *) (base + frontspace);
   if( layout->init)
      (*layout->init)( base, token, layout->baton);
   return( token);
}


/*
 * Copy the lexer's current token ranges into the arena and build a
 * mulle_cpp_token. The source buffer outlives the token, so the ranges stay
 * valid. The token itself lives in the arena.
 */
static struct mulle_cpp_token  *
   mulle_cpp_make_token( struct mulle_cpp *cpp, struct lexer *l)
{
   struct mulle_cpp_token            *token;
   struct lexer_rangearray           *ranges;
   struct lexer_rangearrayenumerator rover;
   struct lexer_range                range;
   struct lexer_range                *dst;
   size_t                            n;
   size_t                            i;

   ranges = &l->token.ranges;
   n      = _lexer_rangearray_get_count( ranges);

   token = mulle_cpp_alloc_token( cpp);
   if( ! token)
      return( NULL);

   token->code           = l->token.code;
   token->kind           = mulle_cpp_token_kind_for_code( l->token.code);
   token->extra_newlines = l->token.extra_newlines;
   token->line           = _lexer_get_current_line( l);
   token->nranges        = n;

   if( n)
   {
      dst = mulle_cpp_alloc( cpp, n * sizeof( *dst), sizeof( void *));
      if( ! dst)
         return( NULL);

      rover = lexer_rangearray_enumerate( ranges);
      i     = 0;
      while( _lexer_rangearrayenumerator_next( &rover, &range))
         dst[ i++] = range;
      lexer_rangearrayenumerator_done( &rover);
      token->ranges = dst;
   }
   return( token);
}


int   mulle_cpp_next_token( struct mulle_cpp *cpp,
                            struct mulle_cpp_token **token)
{
   struct lexer   *l;
   lexer_code_t   code;

   if( ! cpp || ! token)
      return( mulle_cpp_error);

   *token = NULL;
   if( ! cpp->source)
      return( mulle_cpp_need_input);

   l = &cpp->source->lexer;
   _lexer_next( l);
   code = _lexer_get_code( l);

   /* whitespace before a directive is swallowed by the lexer as ignored */
   while( code == lexer_ignored)
   {
      _lexer_next( l);
      code = _lexer_get_code( l);
   }

   *token = mulle_cpp_make_token( cpp, l);
   if( ! *token)
      return( mulle_cpp_error);

   if( lexer_code_is_eof( code))
   {
      mulle_cpp_pop_source( cpp);
      if( ! cpp->source)
         return( mulle_cpp_eof);
   }
   return( mulle_cpp_ok);
}


int   mulle_cpp_token_is_space( struct mulle_cpp_token *token)
{
   return( token && token->kind == mulle_cpp_token_whitespace);
}


int   mulle_cpp_token_is_newline( struct mulle_cpp_token *token)
{
   return( token && token->kind == mulle_cpp_token_newline);
}


int   mulle_cpp_token_is_identifier( struct mulle_cpp_token *token)
{
   return( token && token->kind == mulle_cpp_token_identifier);
}


size_t   mulle_cpp_token_get_length( struct mulle_cpp_token *token)
{
   size_t   i;
   size_t   length;

   if( ! token)
      return( 0);

   length = 0;
   for( i = 0; i < token->nranges; i++)
      length += (size_t) (token->ranges[ i].end - token->ranges[ i].start);
   return( length);
}


size_t   mulle_cpp_token_get_bytes( struct mulle_cpp_token *token,
                                    char *dst, size_t max)
{
   size_t          i;
   size_t          n;
   size_t          len;
   struct lexer_range   *range;

   if( ! token || ! dst || ! max)
      return( 0);

   n = 0;
   for( i = 0; i < token->nranges && n < max; i++)
   {
      range = &token->ranges[ i];
      len   = (size_t) (range->end - range->start);
      if( len > max - n)
         len = max - n;
      memcpy( &dst[ n], range->start, len);
      n += len;
   }
   return( n);
}
