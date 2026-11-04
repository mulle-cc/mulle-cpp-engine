//
//  mulle-cpp-arena.c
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

#define MULLE_CPP_ARENA_DEFAULT_BLOCKSIZE  (64 * 1024)
#define MULLE_CPP_ARENA_ALIGN              sizeof( void *)

struct mulle_cpp_arena_block
{
   struct mulle_cpp_arena_block   *next;
   size_t                         size;    /* usable bytes after header */
   size_t                         used;
   /* payload follows */
};

struct mulle_cpp_arena
{
   struct mulle_cpp_arena_block   *block;
   size_t                         blocksize;
};


static size_t   mulle_cpp_align( size_t n)
{
   return( (n + (MULLE_CPP_ARENA_ALIGN - 1)) & ~(MULLE_CPP_ARENA_ALIGN - 1));
}


struct mulle_cpp_arena   *mulle_cpp_arena_create( size_t blocksize)
{
   struct mulle_cpp_arena   *arena;

   if( ! blocksize)
      blocksize = MULLE_CPP_ARENA_DEFAULT_BLOCKSIZE;

   arena = calloc( 1, sizeof( *arena));
   if( ! arena)
      return( NULL);
   arena->blocksize = blocksize;
   return( arena);
}


void   mulle_cpp_arena_reset( struct mulle_cpp_arena *arena)
{
   struct mulle_cpp_arena_block   *block;
   struct mulle_cpp_arena_block   *next;

   if( ! arena)
      return;

   for( block = arena->block; block; block = next)
   {
      next = block->next;
      free( block);
   }
   arena->block = NULL;
}


void   mulle_cpp_arena_destroy( struct mulle_cpp_arena *arena)
{
   if( ! arena)
      return;
   mulle_cpp_arena_reset( arena);
   free( arena);
}


static struct mulle_cpp_arena_block  *
   mulle_cpp_arena_new_block( struct mulle_cpp_arena *arena, size_t need)
{
   struct mulle_cpp_arena_block   *block;
   size_t                         size;

   size = arena->blocksize;
   if( size < need)
      size = need;

   block = malloc( sizeof( *block) + size);
   if( ! block)
      return( NULL);

   block->next = arena->block;
   block->size = size;
   block->used = 0;
   arena->block = block;
   return( block);
}


void   *mulle_cpp_arena_alloc( struct mulle_cpp_arena *arena, size_t size)
{
   struct mulle_cpp_arena_block   *block;
   size_t                         aligned;
   void                           *p;

   if( ! arena || ! size)
      return( NULL);

   aligned = mulle_cpp_align( size);

   block = arena->block;
   if( ! block || block->used + aligned > block->size)
   {
      block = mulle_cpp_arena_new_block( arena, aligned);
      if( ! block)
         return( NULL);
   }

   p = (char *) block + sizeof( *block) + block->used;
   block->used += aligned;
   memset( p, 0, size);
   return( p);
}
