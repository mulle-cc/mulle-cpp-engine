//
//  MulleASCIIRangesString.m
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
#import "MulleASCIIRangesString.h"

#import "import-private.h"

#import "MulleASCIIString.h"



@interface MulleASCIIRangesStringFreeWhenDone : MulleASCIIRangesString
@end


@interface MulleASCIIRangesSubstring : MulleASCIIRangesString
@end


@implementation MulleASCIIRangesStringFreeWhenDone

- (void) dealloc
{
   NSUInteger   i, n;

   n = _count;
   for( i = 0; i < n; i++)
      mulle_allocator_free( self->_subclassStorage.allocator, _datas[ i].characters);
   [super dealloc];
}

@end


@implementation MulleASCIIRangesSubstring

+ (NSString *) newWithFirstASCIIData:(struct mulle_asciidata *) first
                    middleASCIIDatas:(struct mulle_asciidata *) middle
                               count:(NSUInteger) count
                       lastASCIIData:(struct mulle_asciidata *) last
                       sharingObject:(MulleASCIIRangesString *) sharingObject
{
   NSUInteger                  n;
   NSUInteger                  hash;
   NSUInteger                  length;
   NSUInteger                  total;
   MulleASCIIRangesSubstring   *s;
   struct mulle_asciidata     *dstData;

   n = count;
   if( first)
   {
      if( first->length)
         ++n;
      else
         first = NULL;
   }
   if( last)
   {
      if( last->length)
         ++n;
      else
         last = NULL;
   }

   if( ! n)
      return( (MulleASCIIRangesSubstring *) @"");

   // use TPS ?
#if 0
   if( n == 1)
   {
      srcRange = _mulle_structarray_get_first( array);
      return( [NSString mulleInitWithASCIICharacters:srcRange->start
                                              length:srcRange->length]);
   }
#endif
   if( n == 1)
      return( (MulleASCIIRangesSubstring *) [MulleASCIISubstring newWithASCIIData:*first
                                      sharingObject:(MulleASCIIString *) sharingObject]);

   s     = NSAllocateObject( self, sizeof( struct mulle_utf8data) * (n - 1), NULL);
   hash  = mulle_hash_init_nsstring();
   total = 0;

   dstData = s->_datas;
   if( first)
   {
      hash       = _mulle_ascii_hash_chained_nsstring( first->characters,
                                                       first->length,
                                                       hash);
      total     += first->length;
      *dstData++ = *first;
   }

   while( count)
   {
      assert( middle->length);
      hash       = _mulle_ascii_hash_chained_nsstring( middle->characters,
                                                       middle->length,
                                                       hash);
      total     += middle->length;

      *dstData++ = *middle++;
      --count;
   }

   if( last)
   {
      hash       = _mulle_ascii_hash_chained_nsstring( last->characters,
                                                       last->length,
                                                       hash);
      total     += last->length;
      *dstData++ = *last;
   }

   assert( dstData - &s->_datas[ 0] == n);

   s->_hash   = hash;
   s->_length = total;
   s->_count  = n;

   s->_subclassStorage.sharingObject = [sharingObject retain];

   return( s);
}


- (void) dealloc
{
   [_subclassStorage.sharingObject release];
   [super dealloc];
}

@end


@implementation MulleASCIIRangesString

+ (instancetype) newWithLexerRangeArray:(struct lexer_rangearray *) array
                                   hash:(NSUInteger) hash
                              allocator:(struct mulle_allocator *) allocator
{
   NSUInteger                          n;
   NSUInteger                          length;
   NSUInteger                          total;
   MulleASCIIRangesString              *s;
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  srcRange;
   struct mulle_asciidata             *dstData;
   Class                               cls;

   assert( array);
   n     = _lexer_rangearray_get_count( array);
   assert( n > 1);

   cls = self;
   if( allocator != NULL)
      cls = [MulleASCIIRangesStringFreeWhenDone class];
   s = NSAllocateObject( self, sizeof( struct mulle_asciidata) * (n - 1), NULL);

   total   = 0;
   dstData = s->_datas;
   rover   = lexer_rangearray_enumerate( array);
   while( _lexer_rangearrayenumerator_next( &rover, &srcRange))
   {
      dstData->characters = (char *) srcRange.start;
      dstData->length     = srcRange.end - srcRange.start;
      total              += dstData->length;

      ++dstData;
   }
   lexer_rangearrayenumerator_done( &rover);

   s->_hash   = hash;
   s->_length = total;
   s->_count  = n;

   if( allocator)
      s->_subclassStorage.allocator = allocator;

   return( s);
}


+ (instancetype) newWithQuotedLexerRangeArray:(struct lexer_rangearray *) array
                                    allocator:(struct mulle_allocator *) allocator
{
   NSUInteger                          i;
   NSUInteger                          n;
   NSUInteger                          length;
   NSUInteger                          total;
   MulleASCIIRangesString              *s;
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;
   struct mulle_asciidata             *dstData;
   Class                               cls;
   char                                *start;
   char                                *end;

   assert( array);
   n     = _lexer_rangearray_get_count( array);
   assert( n > 1);

   cls = self;
   if( allocator != NULL)
      cls = [MulleASCIIRangesStringFreeWhenDone class];
   s = NSAllocateObject( self, sizeof( struct mulle_asciidata) * (n - 1), NULL);

   total   = 0;
   i       = 0;
   dstData = s->_datas;
   rover   = lexer_rangearray_enumerate( array);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
   {
      if( i == 0)
      {
         assert( *range.start == '\"' || *range.start == '<');
         range.start++;
      }

      if( i == n - 1)
      {
         range.end--;
         assert( *range.end == '\"' || *range.end == '>');
      }

      dstData->characters = (char *) range.start;
      dstData->length     = range.end - range.start;
      total              += dstData->length;

      ++dstData;
      ++i;
   }
   lexer_rangearrayenumerator_done( &rover);

   s->_hash   = 0;
   s->_length = total;
   s->_count  = n;

   if( allocator)
      s->_subclassStorage.allocator = allocator;

   return( s);
}


- (NSUInteger) hash
{
   NSUInteger   hash;
   NSUInteger   i;

   if( ! _hash)
   {
      hash = mulle_hash_init_nsstring();
      for( i = 0; i < _count; i++)
         hash = _mulle_ascii_hash_chained_nsstring( _datas[ i].characters,
                                                    _datas[ i].length,
                                                    hash);
      _hash = hash;
   }
   return( _hash);
}


- (NSUInteger) length
{
   return( _length);
}

/*
static unichar   characterAtIndex( MulleUTF8RangesString *self, NSUInteger index)
{
   struct mulle_utf8data   *p;
   struct mulle_utf8data   *sentinel;
   char             *last;
   char             *s;
   unichar                  c;

   if( index >= self->_length)
      MulleObjCThrowInvalidIndexException( index);

   p        = self->_ranges;
   sentinel = &self->_ranges[ self->_nRanges];
   do
   {
      s    = p->characters;
      last = &s[ p->length];
      while( s < last)
      {
         c = mulle_utf8_next_utf32character( &s);
         if( ! index)
            return( c);
         --index;
      }
   }
   while( p < sentinel);
   return( 0);
}
*/

static unichar   characterAtIndex( MulleASCIIRangesString *self, NSUInteger index)
{
   struct mulle_asciidata   *p;
   struct mulle_asciidata   *sentinel;
   char              *last;
   char              *s;
   unichar                   c;
   NSUInteger                i;

   p        = self->_datas;
   sentinel = &self->_datas[ self->_count];
   i        = index;
   do
   {
      if( i < p->length)
         return( p->characters[ i]);

      i -= p->length;
      ++p;
   }
   while( p < sentinel);

   MulleObjCThrowInvalidIndexException( index);
   return( 0);
}


- (unichar) characterAtIndex:(NSUInteger)index
{
   return( characterAtIndex( self, index));
}


- (unichar) :(NSUInteger)index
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


static void   grab_utf32( MulleASCIIRangesString *self,
                          SEL sel,
                          mulle_utf32_t *dst,
                          NSRange range)
{

   struct mulle_asciidata   *p;
   NSUInteger                n;
   NSUInteger                remaining;
   NSUInteger                location;
   NSUInteger                copyLength;

   range = MulleObjCValidateRangeAgainstLength( range, self->_length);
   if( ! range.length)
      return;

   p = self->_datas;
   while( p->length <= range.location)
   {
      range.location -= p->length;
      ++p;
   }

   for(;;)
   {
      if( range.location + p->length >= range.length)
      {
         memcpy8to32( dst, &p->characters[ range.location], range.length);
         return;
      }

      copyLength = p->length - range.location;
      memcpy8to32( dst, &p->characters[ range.location], copyLength);
      dst             = &dst[ copyLength];
      range.length   -= copyLength;
      range.location  = 0;
      ++p;
   }
}


- (void) getCharacters:(unichar *) buf
                 range:(NSRange) range
{
   grab_utf32( self, _cmd, buf, range);
}


static NSUInteger   grab_ascii( MulleASCIIRangesString *self,
                                char *dst,
                                NSUInteger maxLength)
{
   struct mulle_asciidata   *p;
   NSUInteger                n;
   NSUInteger                remaining;

   n         = self->_length < maxLength ? self->_length : maxLength;
   remaining = n;
   p         = self->_datas;

   for(;;)
   {
      if( p->length >= remaining)
      {
         memcpy( dst, p->characters, remaining);
         return( n);
      }

      memcpy( dst, p->characters, p->length);
      dst        = &dst[ p->length];
      remaining -= p->length;
      ++p;
   }
}

- (NSUInteger) mulleUTF8StringLength
{
   return( _length);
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
   struct mulle_asciidata   *p;
   struct mulle_asciidata   *sentinel;
   struct mulle_asciidata   *middle;
   struct mulle_asciidata   first;
   struct mulle_asciidata   last;

   range = MulleObjCValidateRangeAgainstLength( range, _length);
//   if( ! range.location && range.length == _length)
//      return( self);
//
//   if( ! range.length)
//      return( @"");

   p        = self->_datas;
   sentinel = &p[ self->_count];

   for( ; p < sentinel; p++)
   {
      if( range.location < p->length)
         break;
      // skip completely if not in range
      range.location -= p->length;
   }

   first.characters = &p->characters[ range.location];
   first.length     = p->length - range.location;
   if( first.length > range.length)
      first.length = range.length;
   // range.location   = 0;
   range.length    -= first.length;
   ++p;

   middle = p;
   for(; p < sentinel; p++)
   {
      if( p->length >= range.length)
      {
         last.characters = p->characters;
         break;
      }
      // use completely
      range.length -= p->length;
   }

   last.length = range.length;
   return( [[MulleASCIIRangesSubstring newWithFirstASCIIData:&first
                                            middleASCIIDatas:middle
                                                       count:p - middle
                                               lastASCIIData:&last
                                               sharingObject:self] autorelease]);
}


- (BOOL) mulleFastGetUTF8Data:(struct mulle_utf8data *) data
{
   if( _count == 1)
   {
      *data = *(struct mulle_utf8data *) &_datas[ 0];
      return( YES);
   }
   return( NO);
}


- (NSString *) mulleDebugContentsDescription
{
   NSMutableString           *s;
   struct mulle_asciidata   *p;
   struct mulle_asciidata   *sentinel;
   NSUInteger                n;
   NSUInteger                remaining;
   char                      *sep;

   s        = [NSMutableString string];
   sep      = "";
   p        = self->_datas;
   sentinel = &self->_datas[ self->_count];
   while( p < sentinel)
   {
      [s appendFormat:@"%s\"%.*s\"",
         sep,
         (int) p->length, p->characters];
      sep = " ";
      ++p;
   }
   return( s);
}


- (NSUInteger) fputs:(FILE *) fp
{
   struct mulle_asciidata   *p;
   struct mulle_asciidata   *sentinel;

   assert( self->_count > 1);

   p        = self->_datas;
   sentinel = &self->_datas[ self->_count];
   while( p < sentinel)
   {
      fwrite( p->characters, p->length, 1, fp);
      ++p;
   }
   return( self->_count - 1);  // ommitted linefeeds
}


- (void) fputsRaw:(FILE *) fp
{
   struct mulle_asciidata   *p;
   struct mulle_asciidata   *sentinel;

   assert( self->_count > 1);

   p        = self->_datas;
   sentinel = &self->_datas[ self->_count];
   while( p < sentinel)
   {
      if( p != self->_datas)
      {
         putc( '\\', fp);
         putc( '\n', fp);  // TODO: need '\r' for windows ?
      }
      fwrite( p->characters, p->length, 1, fp);
      ++p;
   }
}

@end
