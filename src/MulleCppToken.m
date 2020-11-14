//
//  MulleCppToken.m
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
#import "MulleCppToken.h"

#import "import-private.h"

#import "NSString+LexerRanges.h"
#import "NSObject+fputs.h"


@implementation MulleCppToken

static struct
{
   Class   classIdentifier;
   Class   classString;
   Class   classNumber;
   Class   classInteger;
   Class   classCharacters;
   Class   classGeneric;
   Class   classSimple;
   Class   classMultilineComment;
   Class   classSingleSpace;
   Class   classNewline;
} Self;


+ (void) initialize
{
   if( Self.classIdentifier)
      return;

   Self.classIdentifier          = MulleObjCLookupClassByClassID( @selector( MulleCppIdentifierToken));
   Self.classString              = MulleObjCLookupClassByClassID( @selector( MulleCppStringToken));
   Self.classNumber              = MulleObjCLookupClassByClassID( @selector( MulleCppNumberToken));
   Self.classInteger             = MulleObjCLookupClassByClassID( @selector( MulleCppIntegerToken));
   Self.classCharacters          = MulleObjCLookupClassByClassID( @selector( MulleCppCharactersToken));
   Self.classGeneric             = MulleObjCLookupClassByClassID( @selector( MulleCppGenericToken));
   Self.classSimple              = MulleObjCLookupClassByClassID( @selector( MulleCppSimpleToken));
   Self.classMultilineComment    = MulleObjCLookupClassByClassID( @selector( MulleCppMultilineCommentToken));
   Self.classSingleSpace         = MulleObjCLookupClassByClassID( @selector( MulleCppSingleSpaceToken));
   Self.classNewline             = MulleObjCLookupClassByClassID( @selector( MulleCppNewlineToken));
}


+ (instancetype) reusableTokenWithLexer:(struct lexer *) l
                            reuseTokens:(struct MulleCppReuseTokens *) reuse
                        allowLexerToken:(BOOL) allowLexerToken
{
   MulleCppToken <MulleCppReuseableToken>   *token;

   NSParameterAssert( [reuse->identifier isKindOfClass:[MulleCppReuseIdentifierToken class]]);

   switch( l->token.opcode)
   {
   case lexer_identifier :
         token = reuse->identifier;
      break;

   case lexer_string            : token = reuse->string; break;
   case lexer_number            : token = reuse->number; break;
   case lexer_integer           : token = reuse->integer; break;
   case lexer_characters        : token = reuse->characters; break;
   case lexer_multiline_comment : token = reuse->multiline_comment; break;

   case lexer_newline     :
      token = _lexer_is_single_byte( l) ? reuse->newline : nil;
      break;

   case lexer_whitespace  :
      token = _lexer_is_single_byte( l) ? reuse->single_space : nil;
      break;

   case lexer_eol_comment :
      token = nil;
      break;

   case lexer_eof :
      return( nil);

   default  :
      token = nil;
      if( ! _lexer_has_continuations( l) &&
          ! lexer_opcode_is_state_or_error( _lexer_get_opcode( l)))
         token = reuse->simple;
      break;
   }

   token = [token reuseWithLexer:l];
   if( ! token)
      token = [(allowLexerToken ? reuse->lexer : reuse->generic) reuseWithLexer:l];

   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppToken   *token;

   switch( l->token.opcode)
   {
   case lexer_identifier :
      token = [Self.classIdentifier newWithLexer:l];
      break;

   case lexer_string     :
      token = [Self.classString newWithLexer:l];
      break;

   case lexer_number     :
      token = [Self.classNumber newWithLexer:l];
      break;

   case lexer_integer    :
      token = [Self.classInteger newWithLexer:l];
      break;

   case lexer_characters :
      token = [Self.classCharacters newWithLexer:l];
      break;

   case lexer_multiline_comment :
      token = [Self.classMultilineComment newWithLexer:l];
      break;

   case lexer_newline           :
      token = _lexer_is_single_byte( l) ? [Self.classNewline newWithLexer:l] : nil;
      break;

   case lexer_whitespace        :
      token = _lexer_is_single_byte( l) ? [Self.classSingleSpace newWithLexer:l] : nil;
      break;

   case lexer_eol_comment       :
      token = nil;
      break;

   case lexer_eof        :
      return( nil);

   default :
      token = nil;
      if( ! _lexer_has_continuations( l) &&
          ! lexer_opcode_is_state_or_error( _lexer_get_opcode( l)))
         token = [Self.classSimple newWithLexer:l];
      break;
   }
   if( ! token)
      token = [Self.classGeneric newWithLexer:l];
   return( token);
}


+ (instancetype) newWithLexerToken:(struct lexer_token *) t
{
   struct lexer   lexer;

   lexer.token = *t;
   lexer.hash  = 0;
   return( [self newWithLexer:&lexer]);
}


+ (instancetype) newWithObject:(id) obj
{
   MulleCppToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [obj copy];

   return( token);
}


+ (instancetype) newWithOperatorOpcode:(lexer_opcode_t) opcode
{
   MulleCppToken   *token;
   char            *s;

   s = lexer_operator_c_string_description( opcode);
   // we know these characters are static, so we don't release them
   if( lexer_opcode_is_multicharacter( opcode))
      token = [MulleCppGenericToken newWithOpcode:opcode];
   else
      token = [MulleCppSimpleToken newWithOpcode:opcode];
   return( token);
}


- (void) dealloc
{
   [_object release];
   [super dealloc]; // call anywhere you like
}


- (id) copy
{
   MulleCppToken  *clone;

   clone          = NSCopyObject( self, 0, NULL);
   clone->_object = [clone->_object copy];
   return( clone);
}


- (enum MulleCppTokenType) tokenType
{
   abort();
   return( 0);
}


- (lexer_opcode_t) opcode
{
   abort();
   return( lexer_unknown);
}


- (BOOL) isSpace
{
   return( NO);
}


- (BOOL) isIdentifier
{
   return( NO);
}


- (BOOL) isString
{
   return( NO);
}


- (BOOL) isNumber
{
   return( NO);
}


- (BOOL) isNewline
{
   return( NO);
}


- (id) object
{
   return( _object);
}


- (NSUInteger) numberOfNewlines
{
   return( 0);
}

// if we want to output a list of tokens, with description. What do we expect
// ? We want to print what the token textually represented
- (NSString *) description
{
   id   obj;

   obj = [self object];  // unlazy
   if( obj)
      return( [obj description]);
   return( @" "); // sensible ?
}


- (NSString *) stringizeDescription
{
   return( [self description]);
}


- (MulleCppStringToken *) stringize
{
   NSString  *s;

   s = [self stringizeDescription];
   return( [[MulleCppStringToken newWithObject:s] autorelease]);
}


- (void) fputs:(FILE *) fp
{
   id   obj;

   obj = [self object];
   assert( obj);
   [obj fputs:fp];
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   [s appendString:@" "];
   [s appendString:[[self object] debugDescription]];
}


- (NSString *) mulleDebugContentsDescription
{
   auto char         buf[ 128];
   NSMutableString   *description;
   size_t            len;

   len         = lexer_opcode_c_string_description( [self opcode], buf, sizeof( buf));
   description = [NSMutableString stringWithFormat:@"[Opcode=%.*s", (int) len, (char *) buf];
   [self appendToDebugDescription:description];
   [description appendString:@"]"];
   return( description);
}

- (NSString *) mulleQuotedDescriptionIfNeeded
{
   return( [[self description] mulleQuotedDescriptionIfNeeded]);
}

@end


@implementation MulleCppSingleSpaceToken

+ (instancetype) new
{
   MulleCppSingleSpaceToken   *token;

   token = NSAllocateObject( self, 0, NULL);
   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppSingleSpaceToken   *token;

   token = NSAllocateObject( self, 0, NULL);
   return( token);
}

- (lexer_opcode_t) opcode
{
   return( lexer_whitespace);
}


- (BOOL) isSpace
{
   return( YES);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppSingleSpaceTokenType);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   [s appendFormat:@" ' '"];
}


- (void) fputs:(FILE *) fp
{
   putc( ' ', fp);
}


- (void) fputsRaw:(FILE *) fp
{
   putc( ' ', fp);
}


- (NSString *) description
{
   return( @" ");
}

@end


//
// This represents a single newline. It's assumed that
// it appears often enough to be useful. Multiple newlines
// are handled by MulleCppGenericToken
//
@implementation MulleCppNewlineToken

+ (instancetype) new
{
   MulleCppNewlineToken   *token;

   token = NSAllocateObject( self, 0, NULL);
   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppNewlineToken   *token;

   token = NSAllocateObject( self, 0, NULL);
   return( token);
}


- (lexer_opcode_t) opcode
{
   return( lexer_newline);
}


- (BOOL) isSpace
{
   return( YES);
}


- (BOOL) isNewline
{
   return( YES);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppNewlineTokenType);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   [s appendFormat:@" '\\n'"];
}


- (void) fputs:(FILE *) fp
{
   fputc( '\n', fp);
}


- (void) fputsRaw:(FILE *) fp
{
   putc( '\n', fp);
}


- (NSString *) description
{
   return( @"\n");
}


@end


// has no character data and no continuation
@implementation MulleCppSimpleToken

+ (instancetype) newWithOpcode:(lexer_opcode_t) opcode
{
   MulleCppSimpleToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_opcode = opcode;

   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppSimpleToken   *token;

   token            = NSAllocateObject( self, 0, NULL);
   token->_opcode   = _lexer_get_opcode( l);

   NSParameterAssert( ! lexer_opcode_is_state_or_error( token->_opcode));
   NSParameterAssert( ! _lexer_has_continuations( l));

   return( token);
}


- (lexer_opcode_t) opcode
{
   return( _opcode);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppSimpleTokenType);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   if( ! lexer_opcode_is_operator( _opcode))
      [s appendFormat:@" '%c'", (int) lexer_opcode_get_value( _opcode)];
}


- (void) fputs:(FILE *) fp
{
   char   *s;

   assert( ! lexer_opcode_is_state( _opcode));
   assert( ! lexer_opcode_is_error( _opcode));

   if( lexer_opcode_is_operator( _opcode))
   {
      s = lexer_operator_c_string_description( (enum lexer_operator) _opcode);
      fputs( s, fp);
   }
   else
      fputc( lexer_opcode_get_value( _opcode), fp);
}


- (void) fputsRaw:(FILE *) fp
{
   [self fputs:fp];
}


- (NSString *) description
{
   char           *s;
   mulle_utf8_t   c;

   if( lexer_opcode_is_operator( _opcode))
   {
      s = lexer_operator_c_string_description( (enum lexer_operator) _opcode);
      return( [NSString stringWithUTF8String:s]);
   }

   c = lexer_opcode_get_value( _opcode);
   return( [NSString mulleStringWithUTF8Characters:&c
                                            length:1]);
}

@end


// will likely have continuations
@implementation MulleCppLexerRangesToken

- (id) init
{
   _lexer_rangearray_init( &self->_ranges, 0, MulleObjCInstanceGetAllocator( self));
   return( self);
}


+ (instancetype) newWithLexerRangesToCopy:(struct lexer_rangearray *) array
                                   object:(id) object
{
   MulleCppLexerRangesToken   *token;
   size_t                     n;
   size_t                     length;
   mulle_utf8_t               *bytes;

   length = lexer_rangearray_get_length( array);
   token  = NSAllocateObject( self, length, NULL);
   bytes  = MulleObjCInstanceGetExtraBytes( token);
   lexer_rangearray_get_bytes( array, bytes, length);

   _lexer_rangearray_init( &token->_ranges, 1, MulleObjCInstanceGetAllocator( token));
   _lexer_rangearray_add( &token->_ranges, lexer_range_make( bytes, length));

   token->_object = [object copy];  // could copy...

   return( token);
}


+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) array
                             object:(id) object
{
   MulleCppLexerRangesToken   *token;
   size_t                     n;

   token = NSAllocateObject( self, 0, NULL);

   token->_object = [object copy];  // could copy...

   n = lexer_rangearray_get_count( array);
   _lexer_rangearray_init( &token->_ranges, n, MulleObjCInstanceGetAllocator( token));
   _lexer_rangearray_add_rangearray( &token->_ranges, array);

   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   return( [self newWithLexerRanges:_lexer_get_ranges( l)
                             object:nil]);
}


- (instancetype) reuseWithLexer:(struct lexer *) l
{
   NSParameterAssert( [self conformsToProtocol:@protocol( MulleCppReuseableToken)]);

   [self->_object autorelease];
   self->_object  = nil;

   _lexer_rangearray_reset( &self->_ranges);
   _lexer_rangearray_add_rangearray( &self->_ranges, _lexer_get_ranges( l));

   return( self);
}


- (void) addDescriptionToLexerRanges:(struct lexer_rangearray *) array
                                 tmp:(struct mulle_utf8data) tmp
{
   struct mulle_utf8data   utf8_data;

   if( ! _lexer_rangearray_get_count( &_ranges))
   {
      utf8_data = MulleStringGetUTF8Data( [self description], tmp);
      _lexer_rangearray_add( array, lexer_range_make( utf8_data.characters,
                                                      utf8_data.length));
   }
   else
      _lexer_rangearray_add_rangearray( array, &_ranges);
}


+ (instancetype)  tokenByCombiningLexerRangesToken:(MulleCppLexerRangesToken *) left
                              withLexerRangesToken:(MulleCppLexerRangesToken *) right
{
   MulleCppLexerRangesToken   *token;
   struct lexer_rangearray    array;
   auto mulle_utf8_t          buf1[ 128];
   auto mulle_utf8_t          buf2[ 128];

   _lexer_rangearray_init( &array, 2, NULL);
   [left addDescriptionToLexerRanges:&array
                                 tmp:mulle_utf8data_make( buf1, sizeof( buf1))];
   [right addDescriptionToLexerRanges:&array
                                  tmp:mulle_utf8data_make( buf2, sizeof( buf2))];

   token = [[self newWithLexerRangesToCopy:&array
                                    object:nil] autorelease];
   _lexer_rangearray_done( &array);

   return( token);
}


+ (instancetype) tokenByCombiningLexerRangesToken:(MulleCppLexerRangesToken *) left
                              withIdentifierToken:(MulleCppIdentifierToken *) right
{
   MulleCppLexerRangesToken   *token;
   struct lexer_rangearray    array;
   struct mulle_utf8data     utf8_data;
   auto mulle_utf8_t          buf1[ 128];
   auto mulle_utf8_t          buf2[ 128];

   _lexer_rangearray_init( &array, 2, NULL);
   [left addDescriptionToLexerRanges:&array
                                  tmp:mulle_utf8data_make( buf1, sizeof( buf1))];

   utf8_data = MulleStringGetUTF8Data( [right object],
                                       mulle_utf8data_make( buf2, sizeof( buf2)));
   _lexer_rangearray_add( &array, lexer_range_make( utf8_data.characters,
                                                    utf8_data.length));

   token = [[self newWithLexerRangesToCopy:&array
                                    object:nil] autorelease];
   _lexer_rangearray_done( &array);

   return( token);
}


- (void) dealloc
{
   _lexer_rangearray_done( &_ranges);

   [super dealloc]; // call anywhere you like
}


static void   lexer_rangearray_append_debug_description( struct lexer_rangearray *array,
                                                         NSMutableString *s)
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;
   char                                *sep;

   sep = "";
   rover = lexer_rangearray_enumerate( array);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
   {
      [s appendFormat:@"%s\"%.*s\"", sep,
                                     (int) (range.end - range.start),
                                     (char *) range.start];
      sep = " ";
   }
   lexer_rangearrayenumerator_done( &rover);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   id    obj;

   obj = [self object];
   if( obj)
   {
      [s appendString:@" Object="];
      // problem here is, if we use description we don't get quotes
      // if we use debugDescription we get ugly class names and other
      // things that don't look good in tests
      [s appendString:[obj description]];
   }
   else
   {
      [s appendString:@" Ranges="];
      lexer_rangearray_append_debug_description( &_ranges, s);
   }
}


- (void) fputs:(FILE *) fp
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;

   rover = lexer_rangearray_enumerate( &_ranges);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
      fwrite( range.start, 1, (int) (range.end - range.start), fp);
   lexer_rangearrayenumerator_done( &rover);
}


- (void) fputsRaw:(FILE *) fp
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;
   unsigned int                        line;

   line  = 0;
   rover = lexer_rangearray_enumerate( &_ranges);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
   {
      if( line)
      {
         putc( '\\', fp);
         putc( '\n', fp);
      }
      fwrite( range.start, 1, (int) (range.end - range.start), fp);
      ++line;
   }
   lexer_rangearrayenumerator_done( &rover);
}


- (NSString *) description
{
   NSMutableString                     *s;
   NSString                            *tmp;
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;

   if( ! _lexer_rangearray_get_count( &_ranges))
      return( [[self object] description]);

   s = [NSMutableString string];

   rover = lexer_rangearray_enumerate( &_ranges);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
   {
      tmp = [NSString mulleStringWithUTF8Characters:range.start
                                             length:(range.end - range.start)];
      [s appendString:tmp];
   }
   lexer_rangearrayenumerator_done( &rover);
   return( s);
}

@end


@implementation MulleCppGenericToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppGenericToken  *token;

   token = [self newWithLexerRanges:_lexer_get_ranges( l)
                             opcode:_lexer_get_opcode( l)];
   return( token);
}


+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) ranges
                             opcode:(lexer_opcode_t) opcode
{
   MulleCppGenericToken   *token;

   NSParameterAssert( opcode);

   token = [super newWithLexerRanges:ranges
                              object:nil];
   token->_opcode = opcode;
   return( token);
}


+ (instancetype) newWithObject:(id) object
                        opcode:(lexer_opcode_t) opcode;
{
   MulleCppGenericToken   *token;

   NSParameterAssert( opcode);

   token = [super newWithObject:object];
   token->_opcode = opcode;
   return( token);
}


+ (instancetype) newWithOpcode:(lexer_opcode_t) opcode
{
   MulleCppGenericToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_opcode = opcode;

   return( token);
}


- (instancetype) reuseWithLexer:(struct lexer *) l
{
   NSParameterAssert( [self conformsToProtocol:@protocol( MulleCppReuseableToken)]);

   self = [super reuseWithLexer:l];
   self->_opcode = _lexer_get_opcode( l);

   return( self);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppGenericTokenType);
}


- (lexer_opcode_t) opcode
{
   return( self->_opcode);
}


- (BOOL) isNumber
{
   return( lexer_opcode_is_number( self->_opcode));
}


- (BOOL) isSpace
{
   return( lexer_opcode_is_space( self->_opcode));
}


- (BOOL) isNewline
{
   return( lexer_opcode_is_newline( self->_opcode));
}


- (NSString *) description
{
   char   *s;

   if( lexer_opcode_is_operator( self->_opcode))
   {
      // TODO: use switch and static strings ?
      s = lexer_operator_c_string_description( self->_opcode);
      return( [NSString stringWithUTF8String:s]);
   }

   if( lexer_opcode_is_space( self->_opcode))
      return( @" "); // collapse multiple whitespace into 1
   return( [super description]);
}
@end


@implementation MulleCppNumberToken

- (lexer_opcode_t) opcode
{
   return( lexer_number);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppNumberTokenType);
}


- (BOOL) isNumber
{
   return( YES);
}


- (id) object
{
   long double    ld;
   mulle_utf8_t   *end;
   mulle_utf8_t   buf[ 256];
   size_t         n;

   if( _object)
      return( _object);

   n       = _lexer_rangearray_get_bytes( &_ranges, buf, sizeof( buf) - 1);
   buf[ n] = 0;
   ld      = strtold( (char *) buf, (char **) &end);
   if( end - buf != n)
      return( nil);

   _object = [[NSNumber alloc] initWithLongDouble:ld];
   return( _object);
}

@end


@implementation MulleCppIntegerToken

- (id) object
{
   long long      ll;
   mulle_utf8_t   *end;
   mulle_utf8_t   buf[ 256];
   size_t         n;

   if( _object)
      return( _object);

   n       = _lexer_rangearray_get_bytes( &_ranges, buf, sizeof( buf) - 1);
   buf[ n] = 0;
   ll      = strtoll( (char *) buf, (char **) &end, 0);
   if( end - buf != n)
      return( nil);

   _object = [[NSNumber alloc] initWithLongLong:ll];
   return( _object);
}


- (lexer_opcode_t) opcode
{
   return( lexer_integer);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppIntegerTokenType);
}


- (BOOL) isNumber
{
   return( YES);
}

@end


@implementation MulleCppCharactersToken

static uint32_t   characters_from_lexer_rangearray( struct lexer_rangearray *array)
{
   mulle_utf8_t   *end;
   mulle_utf8_t   *s;
   mulle_utf8_t   buf[ 256];
   size_t         n;
   uint32_t       u32;
   unsigned int   c;

   n   = _lexer_rangearray_get_bytes( array, buf, sizeof( buf));
   u32 = 0;
   end = &buf[ n] - 1;

   assert( buf[ 0] == '\'');
   assert( *end == '\'');

   for( s = &buf[ 1]; s < end; s++)
   {
      u32 <<= 8;

      if( *s == '\\')
      {
         ++s;
         c    = _mulle_unescape_octal_digits( (char *) s,
                                              (size_t) (end - s),
                                              (char **) &s);
         u32 |= c;
         --s;  // dial back for s++ loop
      }
      else
         u32 |= *s;
   }
   return( u32);
}


- (id) object
{
   unsigned long   u32;

   if( _object)
      return( _object);

   u32 = characters_from_lexer_rangearray( &_ranges);
   _object = [[NSNumber alloc] initWithUnsignedLong:u32];
   return( _object);
}


- (lexer_opcode_t) opcode
{
   return( lexer_characters);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppCharactersTokenType);
}


- (BOOL) isNumber
{
   return( YES);
}


static char   *print_oct( char *s, unsigned char value)
{
   if( value >= 32 && value < 127)
   {
      *s++ = value;
      return( s);;
   }

   *s++ = '\\';
   *s++ = '0';
   if( value)
   {
      *s++ = ((value >> 6) & 0x7) + '0';
      *s++ = ((value >> 3) & 0x7) + '0';
      *s++ = ((value >> 0) & 0x7) + '0';
   }
   return( s);
}


static void   print_characters( char text[ 24], NSUInteger value)
{
   char   *s;

   s   = text;
   *s++ ='\'';

   s = print_oct( s, (value >> 24) & 0xFF);
   s = print_oct( s, (value >> 16) & 0xFF);
   s = print_oct( s, (value >> 8) & 0xFF);
   s = print_oct( s, (value >> 0) & 0xFF);

   *s++ = '\'';
   *s++ = 0;

   assert( s - text <= 24);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   char   text[ 24];
   id     obj;

   obj = [self object];
   if( obj)
   {
      print_characters( text, [obj unsignedIntegerValue]);
      [s appendFormat:@" Object=%s", text];
   }
   else
      [super appendToDebugDescription:s];
}

@end


@implementation MulleCppIdentifierToken

+ (instancetype) newWithObject:(id) object
{
   MulleCppIdentifierToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [object copy];

   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppIdentifierToken  *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [NSString newWithLexerRangeArray:_lexer_get_ranges( l)
                                                hash:_lexer_get_hash( l)
                                           allocator:NULL];
   return( token);
}


- (lexer_opcode_t) opcode
{
   return( lexer_identifier);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppIdentifierTokenType);
}


- (BOOL) isIdentifier
{
   return( YES);
}


- (BOOL) isStrictlyConforming
{
   return( [self->_object rangeOfString:@"$"].length == 0);
}


- (NSString *) stringizeDescription
{
   return( self->_object);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   [s appendString:@" \""];
   [s appendString:self->_object];
   [s appendString:@"\""];
}


- (NSString *) description
{
   return( self->_object);
}

- (void) fputs:(FILE *) fp
{
   [self->_object fputs:fp];
}


- (void) fputsRaw:(FILE *) fp
{
   [self->_object fputsRaw:fp];  // unquoted!
}

@end


@implementation MulleCppStringToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppStringToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [NSString newWithLexer:l];
   return( token);
}

//
// the string contents must be escaped here already. the string
// does not have surrounding quotes
//
+ (instancetype) newWithObject:(id) object
{
   MulleCppStringToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [object copy];

   return( token);
}


- (lexer_opcode_t) opcode
{
   return( lexer_string);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppStringTokenType);
}


- (BOOL) isString
{
   return( YES);
}


// C escape quoting
- (NSString *) stringizeDescription
{
   struct mulle_allocator   *allocator;
   NSUInteger               dst_length;
   NSUInteger               length;
   mulle_utf8_t             *buf;
   mulle_utf8_t             *dst;
   mulle_utf8_t             *s;
   mulle_utf8_t             *sentinel;
   mulle_utf8_t             c;
   NSString                 *string;

   string = [self object];  // unlazy for subclasses
   length = [string mulleUTF8StringLength];
   if( ! length)
      return( @"\\\"\\\"");

   allocator = MulleObjCInstanceGetAllocator( self);
   buf       = (mulle_utf8_t *) mulle_allocator_malloc( allocator, length * 3 + 2 * 2 + 1);

   // place source in the back of our buffer
   // then quote from the start
   s      = &buf[ length * 2 + 2 * 2 + 1];
   dst    = buf;

   [string mulleGetUTF8Characters:s
                        maxLength:length];

   *dst++ = '\\';
   *dst++ = '\"';
   dst    = MulleUTF8StringEscape( mulle_utf8data_make( s, length), dst);
   *dst++ = '\\';
   *dst++ = '\"';
   *dst++ = 0;

   dst_length = dst - buf;
   buf        = mulle_allocator_realloc( allocator, buf, dst_length);
   return( [NSString mulleStringWithUTF8CharactersNoCopy:buf
                                                  length:dst_length
                                               allocator:allocator]);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   id         obj;
   NSString   *string;

   [s appendString:@" Object=\""];
   // problem here is, if we use description we don't get quotes
   // if we use debugDescription we get ugly class names and other
   // things that don't look good in tests
   string = [self object];
   NSParameterAssert( [string isKindOfClass:[NSString class]]);
   [s appendString:string];
   [s appendString:@"\""];
}

- (void) fputs:(FILE *) fp
{
   fputc( '"', fp);
   [[self object] fputs:fp];  // unlazy for subclasses
   fputc( '"', fp);
}

- (void) fputsRaw:(FILE *) fp
{
   fputc( '"', fp);
   [[self object] fputsRaw:fp];  // unlazy for subclasses
   fputc( '"', fp);
}

@end


@implementation MulleCppMultilineCommentToken

+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) ranges
                   numberOfNewlines:(NSUInteger) lines
{
   MulleCppMultilineCommentToken  *token;

   NSParameterAssert( _lexer_rangearray_get_count( ranges) == 1);
   token = [super newWithLexerRanges:ranges
                              object:nil];
   token->_numberOfNewlines = lines;

   return( token);
}


- (NSUInteger) numberOfNewlines
{
   return( self->_numberOfNewlines);
}


- (lexer_opcode_t) opcode
{
   return( lexer_multiline_comment);
}


- (BOOL) isSpace
{
   return( YES);
}

@end


/*
 * REUSE TOKENS
 *
 * Initially created with +new, so we need an init that produces
 * a reusable token.
 */
PROTOCOLCLASS_IMPLEMENTATION( MulleCppReuseableToken)

- (id) retain
{
   abort();
   return( nil);
}

PROTOCOLCLASS_END()


@implementation MulleCppReuseGenericToken

- (id) copy
{
   id   clone;

   clone = [MulleCppGenericToken newWithLexerRanges:&self->_ranges
                                             opcode:self->_opcode];
   return( clone);
}

@end


@implementation MulleCppReuseIdentifierToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   [self->_object autorelease];
   self->_object = [NSString newWithLexerRangeArray:_lexer_get_ranges( l)
                                               hash:_lexer_get_hash( l)
                                          allocator:NULL];
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppIdentifierToken newWithObject:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseNumberToken

- (id) copy
{
   id   clone;

   clone = [MulleCppNumberToken newWithLexerRanges:&self->_ranges
                                            object:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseIntegerToken

- (id) copy
{
   id   clone;

   clone = [MulleCppIntegerToken newWithLexerRanges:&self->_ranges
                                             object:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseCharactersToken

- (id) copy
{
   MulleCppCharactersToken   *clone;

   clone = [MulleCppCharactersToken newWithLexerRanges:&self->_ranges
                                                object:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseSimpleToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   self->_opcode = _lexer_get_opcode( l);
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppSimpleToken newWithOpcode:self->_opcode];
   return( clone);
}

@end


@implementation MulleCppReuseStringToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   [self->_object autorelease];
   self->_object = [NSString newWithLexer:l];
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppStringToken newWithObject:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseMultilineCommentToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   self = [super reuseWithLexer:l];
   self->_numberOfNewlines = _lexer_get_extra_newlines( l);

   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppMultilineCommentToken newWithLexerRanges:&self->_ranges
                                            numberOfNewlines:self->_numberOfNewlines];
   return( clone);
}

@end


@implementation MulleCppReuseGenericLexerToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   self->_lexer  = l;
   return( self);
}


- (lexer_opcode_t) opcode
{
   return( _lexer_get_opcode( self->_lexer));
}


- (NSUInteger) line
{
   return( _lexer_get_start_line( self->_lexer));
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppGenericTokenType);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   lexer_rangearray_append_debug_description( &self->_lexer->token.ranges, s);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppGenericToken newWithLexer:self->_lexer];
   return( clone);
}


- (void) fputs:(FILE *) fp
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;

   rover = lexer_rangearray_enumerate( _lexer_get_ranges( _lexer));
   while( _lexer_rangearrayenumerator_next( &rover, &range))
      fwrite( range.start, 1, (int) (range.end - range.start), fp);
   lexer_rangearrayenumerator_done( &rover);
}


- (void) fputsRaw:(FILE *) fp
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;
   unsigned int                        line;

   line  = 0;
   rover = lexer_rangearray_enumerate( _lexer_get_ranges( _lexer));
   while( _lexer_rangearrayenumerator_next( &rover, &range))
   {
      if( line)
      {
         fputc( '\\', fp);
         fputc( '\n', fp);
      }
      fwrite( range.start, 1, (int) (range.end - range.start), fp);
      ++line;
   }
   lexer_rangearrayenumerator_done( &rover);
}

@end


@implementation MulleCppReuseNewlineToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppNewlineToken new];
   return( clone);
}

@end


@implementation MulleCppReuseSingleSpaceToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppSingleSpaceToken new];
   return( clone);
}

@end

