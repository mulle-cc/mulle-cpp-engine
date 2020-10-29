//
//  NSString+LexerRanges.m
//  MulleCPreprocessor
//
//  Copyright (c) 2020 Nat! - Mulle kybernetiK.
//  Copyright (c) 2020 Codeon GmbH.
//  All rights reserved.
//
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
#import "NSString+LexerRanges.h"

#import "import-private.h"

#import "MulleASCIIString.h"
#import "MulleASCIIRangesString.h"


@implementation NSString ( LexerRanges)

static NSString  *newWithLexerRangeArray( Class self,
                                          struct lexer_rangearray *array,
                                          NSUInteger hash,
                                          struct mulle_allocator *allocator)
{
   NSUInteger           n;
   struct lexer_range   *range;

   if( ! array)
      return( nil);

   n = _lexer_rangearray_get_count( array);
   if( n == 0)
      return( @"");

   if( n == 1)
   {
      range = _lexer_rangearray_get( array, 0);
      return( [MulleASCIIString newWithLexerRange:range
                                             hash:hash
                                        allocator:allocator]);
   }
   return( [MulleASCIIRangesString newWithLexerRangeArray:array
                                                     hash:hash
                                                allocator:allocator]);
}


static NSString  *newWithQuotedLexerRangeArray( Class self,
                                                struct lexer_rangearray *array,
                                                NSUInteger hash,
                                                struct mulle_allocator *allocator)
{
   NSUInteger           n;
   struct lexer_range   *range;

   assert( array);
   assert( _lexer_rangearray_get_count( array));

   n = _lexer_rangearray_get_count( array);
   if( n == 1)
   {
      range = _lexer_rangearray_get( array, 0);
      return( [MulleASCIIString newWithQuotedLexerRange:range
                                              allocator:allocator]);
   }
   return( [MulleASCIIRangesString newWithQuotedLexerRangeArray:array
                                                      allocator:allocator]);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   if( ! l)
      return( nil);
   if( _lexer_is_string( l) || _lexer_is_lozenge_string( l))
      return( newWithQuotedLexerRangeArray( self, &l->token.ranges, 0, NULL));
   return( newWithLexerRangeArray( self, &l->token.ranges, _lexer_get_hash( l), NULL));
}


+ (instancetype) newWithLexerRangeArray:(struct lexer_rangearray *) array
                                   hash:(NSUInteger) hash
                              allocator:(struct mulle_allocator *) allocator
{
   return( newWithLexerRangeArray( self, array, hash, allocator));
}


+ (instancetype) newWithLexerRangeArray:(struct lexer_rangearray *) array
                              allocator:(struct mulle_allocator *) allocator
{
   return( newWithLexerRangeArray( self, array, 0, allocator));
}


+ (instancetype) newWithQuotedLexerRangeArray:(struct lexer_rangearray *) array
                                    allocator:(struct mulle_allocator *) allocator
{
   return( newWithQuotedLexerRangeArray( self, array, 0, allocator));
}

@end
