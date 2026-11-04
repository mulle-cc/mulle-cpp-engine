//
//  MulleASCIIString.m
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
#import "MulleASCIIString.h"

#import "import-private.h"

@implementation MulleASCIIStringFreeWhenDone

- (void) dealloc
{
   mulle_allocator_free( _allocator, _data.characters);
   [super dealloc];
}
@end


@implementation MulleASCIISubstring

+ (NSString *) newWithASCIIData:(struct mulle_asciidata) data
                  sharingObject:(MulleASCIIString *) sharingObject
{
   MulleASCIISubstring   *obj;

   obj = [self newWithASCIIData:data
                       allocator:NULL];
   obj->_sharingObject = [sharingObject retain];
   return( obj);
}

- (void) dealloc
{
   [_sharingObject release];
   [super dealloc];
}
@end


@implementation MulleASCIIString

MULLE_C_NONNULL_FIRST
static MulleASCIIString  *newString( Class self,
                                     struct lexer_range *range,
                                     NSUInteger hash,
                                     struct mulle_allocator *allocator)
{
   MulleASCIIString     *s;
   Class                cls;

   if( ! range)
      return( nil);

   cls = self;
   assert( ! [self isKindOfClass:[MulleASCIIStringFreeWhenDone class]]);
   if( allocator != NULL)
      cls = [MulleASCIIStringFreeWhenDone class];

   s                   = NSAllocateObject( cls, 0, NULL);
   s->_data.characters = (char *) range->start;
   s->_data.length     = range->end - range->start;
   s->_hash            = hash;

   if( allocator)
      ((MulleASCIIStringFreeWhenDone *) s)->_allocator = allocator;
   return( s);
}


+ (instancetype) newWithLexerRange:(struct lexer_range *) range
                              hash:(NSUInteger) hash
                         allocator:(struct mulle_allocator *) allocator;
{
   MulleASCIIString          *s;

   assert( range);

   s = newString( self, range, hash, allocator);
   return( s);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleASCIIString          *s;
   struct lexer_token        *t;
   struct lexer_rangearray   *array;
   struct lexer_range        *range;

   if( ! l)
      return( nil);

   t     = _lexer_get_token( l);
   assert( _lexer_token_get_rangearray_count( t) == 1);
   array = _lexer_token_get_rangearray( t);
   range = _lexer_rangearray_get( array, 0);

   s = newString( self, range, _lexer_get_hash( l), NULL);
   return( s);
}


+ (instancetype) newWithQuotedLexerRange:(struct lexer_range *) srcRange
                               allocator:(struct mulle_allocator *) allocator
{
   MulleASCIIString     *s;
   Class                cls;
   struct lexer_range   range;

   assert( srcRange);

   range = *srcRange;
   assert( *range.start == '\"' || *range.start == '<');
   range.start++;
   range.end--;
   assert( *range.end == '\"' || *range.end == '>');

   assert( range.start <= range.end);

   if( range.start == range.end)
      return( newString( self, &range, 0, allocator));

   s = newString( self, &range, 0, allocator);
   return( s);
}


+ (instancetype) newWithASCIIData:(struct mulle_asciidata) data
                        allocator:(struct mulle_allocator *) allocator
{
   MulleASCIIString     *s;
   Class                cls;
   struct lexer_range   range;

   if( ! data.length)
      return( (MulleASCIIString *) @"");

   assert( data.characters);
   if( data.length == -1)
      data.length = strlen( data.characters);

   range.start = (char *) data.characters;
   range.end   = (char *) &data.characters[ data.length];

   s = newString( self, &range, 0, allocator);
   return( s);
}


+ (instancetype) newWithCString:(char *) s
{
   struct mulle_asciidata   data;

   data.characters = s;
   data.length     = -1;
   return( [self newWithASCIIData:data
                        allocator:NULL]);
}


- (NSUInteger) hash
{
   if( ! _hash)
      _hash = _mulle_ascii_hash_nsstring( _data.characters, _data.length);
   return( _hash);
}


- (NSUInteger) length
{
   return( _data.length);
}


static unichar   characterAtIndex( MulleASCIIString *self, NSUInteger index)
{
   if( index >= self->_data.length)
      MulleObjCThrowInvalidIndexException( index);
   return( self->_data.characters[ index]);
}


- (unichar) characterAtIndex:(NSUInteger) index
{
   return( characterAtIndex( self, index));
}


- (unichar) :(NSUInteger) index
{
   return( characterAtIndex( self, index));
}


static inline void    memcpy8to32( mulle_utf32_t *dst, char *src, size_t length)
{
   mulle_utf32_t   *sentinel;

   sentinel = &dst[ length];
   while( dst < sentinel)
      *dst++ = *src++;
}


static void   grab_utf32( MulleASCIIString *self,
                          SEL sel,
                          mulle_utf32_t *dst,
                          NSRange range)
{
   range = MulleObjCValidateRangeAgainstLength( range, self->_data.length);
   memcpy8to32( dst, &self->_data.characters[ range.location], range.length);
}


- (void) getCharacters:(unichar *) buf
                 range:(NSRange) range
{
   grab_utf32( self, _cmd, buf, range);
}


static NSUInteger   grab_ascii( MulleASCIIString *self,
                                char *dst,
                                NSUInteger maxLength)
{
   NSUInteger   n;

   n = self->_data.length < maxLength ? self->_data.length : maxLength;
   memcpy( dst, self->_data.characters, n);
   return( n);
}


- (NSUInteger) mulleGetASCIICharacters:(char *) buf
                             maxLength:(NSUInteger) maxLength
{
   return( grab_ascii( self, buf, maxLength));
}


- (NSUInteger) mulleGetUTF8Characters:(char *) buf
                            maxLength:(NSUInteger) maxLength
{
   return( grab_ascii( self, (char *) buf, maxLength));
}


- (NSString *) substringWithRange:(NSRange) range
{
   struct mulle_asciidata   data;

   range           = MulleObjCValidateRangeAgainstLength( range, _data.length);
//   if( ! range.location && range.length == _length)
//      return( self);
//
//   if( ! range.length)
//      return( @"");

   data.characters = &self->_data.characters[ range.location];
   data.length     = range.length;

   return( [[MulleASCIISubstring newWithASCIIData:data
                                    sharingObject:self] autorelease]);
}


- (BOOL) mulleFastGetUTF8Data:(struct mulle_utf8data *) data
{
   *data = *(struct mulle_utf8data *) &_data;
   return( YES);
}

- (NSUInteger) mulleUTF8StringLength
{
   return( _data.length);
}

- (NSString *) mulleDebugContentsDescription
{
   return( [NSString stringWithFormat:@"\"%.*s\"",
                 (int) self->_data.length, self->_data.characters]);
}


- (NSUInteger) fputs:(FILE *) fp
{
   fwrite( self->_data.characters, (int) self->_data.length, 1, fp);
   return( 0);  // no linefeeds suppressed (or emitted)
}


- (void) fputsRaw:(FILE *) fp
{
   fwrite( self->_data.characters, (int) self->_data.length, 1, fp);
}

@end
