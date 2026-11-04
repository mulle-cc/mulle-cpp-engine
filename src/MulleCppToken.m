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
   Class   classMultilineComment;
   Class   classSimple;
   Class   classSingleSpace;
   Class   classSingleNewline;

   MulleCppSingleSpaceToken     *singleSpace;
   MulleCppSingleNewlineToken   *singleNewline;
   // the number of possible "simple" tokens is finite, so we can cache them
   // easy
   MulleCppSimpleToken          *simpleToken[ 256];
} Self;


static MulleCppSimpleToken   *simpleTokenWithOpcode( lexer_code_t code);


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
   Self.classMultilineComment    = MulleObjCLookupClassByClassID( @selector( MulleCppMultilineCommentToken));
   Self.classSimple              = MulleObjCLookupClassByClassID( @selector( MulleCppSimpleToken));
   Self.classSingleSpace         = MulleObjCLookupClassByClassID( @selector( MulleCppSingleSpaceToken));
   Self.classSingleNewline       = MulleObjCLookupClassByClassID( @selector( MulleCppSingleNewlineToken));
   // need to be set by subclasses
}


+ (void) deinitialize
{
   MulleCppSimpleToken   **p;
   MulleCppSimpleToken   **sentinel;

   // when testing with ephemeral shared instances
   [Self.singleSpace release];
   Self.singleSpace = nil;
   [Self.singleNewline release];
   Self.singleNewline = nil;

   p        = Self.simpleToken;
   sentinel = &p[ 256];
   while( p < sentinel)
   {
      [*p release];
      *p++ = nil;
   }
}


+ (instancetype) reusableTokenWithLexer:(struct lexer *) l
                            reuseTokens:(struct MulleCppReuseTokens *) reuse
                        allowLexerToken:(BOOL) allowLexerToken
{
   MulleCppToken   *token;

   NSParameterAssert( reuse);
   NSParameterAssert( [reuse->identifier isKindOfClass:[MulleCppReuseIdentifierToken class]]);

   switch( l->token.code)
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
      token = _lexer_is_single_byte_no_continuations( l)
                  ? reuse->newline
                  : nil;
      break;

   case lexer_whitespace  :      // also check that we don't get " \\n"
                                 // we need to preserve continuations
      token = _lexer_is_single_byte_no_continuations( l)
                  ? reuse->single_space
                  : nil;
      break;

   case lexer_eol_comment :
      token = nil;
      break;

   case lexer_eof :
      return( nil);

   default  :
      token = nil;
      if( ! _lexer_has_continuations( l) &&
          ! lexer_code_is_state_or_error( _lexer_get_code( l)))
      {
         token = simpleTokenWithOpcode( _lexer_get_code( l));
         return( token);
      }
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

   switch( l->token.code)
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
      token = _lexer_is_single_byte_no_continuations( l)
                  ? [Self.classSingleNewline newWithLexer:l]
                  : nil;
      break;

   case lexer_whitespace        :
      token = _lexer_is_single_byte_no_continuations( l)
                  ? [Self.classSingleSpace newWithLexer:l]
                  : nil;
      break;

   case lexer_eol_comment       :
      token = nil;
      break;

   case lexer_eof        :
      return( nil);

   default :
      token = nil;
      if( ! _lexer_has_continuations( l) &&
          ! lexer_code_is_state_or_error( _lexer_get_code( l)))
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


+ (instancetype) newWithTokenCode:(lexer_code_t) code
{
   MulleCppToken   *token;
   char            *s;

   s = lexer_operator_code_c_string_description( code);
   // we know these characters are static, so we don't release them
   if( lexer_code_is_multichar_start( code) || lexer_code_is_multichar( code))
      token = [MulleCppGenericToken newWithOpcode:code];
   else
      token = [MulleCppSimpleToken newWithOpcode:code];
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


- (NSUInteger) tokenType
{
   abort();
   return( 0);
}


- (lexer_code_t) tokenCode
{
   abort();
   return( lexer_unknown);
}


- (BOOL) isSpace
{
   return( NO);
}


- (BOOL) isCharacters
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


- (BOOL) isSameLine
{
   return( YES);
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


- (NSUInteger) fputs:(FILE *) fp
{
   id   obj;

   obj = [self object];
   assert( obj);
   [obj fputs:fp];
   return( 0);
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

   len         = lexer_code_c_string_description( [self tokenCode], buf, sizeof( buf));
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

+ (void) initialize
{
   if( Self.singleSpace)
      return;

   assert( Self.classSingleSpace);
   Self.singleSpace = NSAllocateObject( Self.classSingleSpace, 0, NULL);
}


+ (instancetype) new
{
   return( [Self.singleSpace retain]);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   return( [Self.singleSpace retain]);
}


- (instancetype) reuseWithLexer:(struct lexer *) l
{
   return( self);
}


- (id) copy
{
   return( _mulle_objc_object_retain( self, (mulle_objc_methodid_t) _cmd, NULL));
}


- (id) retain
{
   return( _mulle_objc_object_retain( self, (mulle_objc_methodid_t) _cmd, NULL));
}


- (lexer_code_t) tokenCode
{
   return( lexer_whitespace);
}


- (BOOL) isSpace
{
   return( YES);
}


- (NSUInteger) tokenType
{
   return( MulleCppSingleSpaceTokenType);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   [s appendFormat:@" ' '"];
}


- (NSUInteger) fputs:(FILE *) fp
{
   putc( ' ', fp);
   return( 0);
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
@implementation MulleCppSingleNewlineToken

+ (void) initialize
{
   if( Self.singleNewline)
      return;

   assert( Self.classSingleNewline);
   Self.singleNewline = NSAllocateObject( Self.classSingleNewline, 0, NULL);
}


+ (instancetype) new
{
   return( [Self.singleNewline retain]);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   return( [Self.singleNewline retain]);
}


- (instancetype) reuseWithLexer:(struct lexer *) l
{
   return( self);
}


- (lexer_code_t) tokenCode
{
   return( lexer_newline);
}


- (id) copy
{
   return( _mulle_objc_object_retain( self, (mulle_objc_methodid_t) _cmd, NULL));
}


- (id) retain
{
   return( _mulle_objc_object_retain( self, (mulle_objc_methodid_t) _cmd, NULL));
}


- (BOOL) isSpace
{
   return( YES);
}


- (BOOL) isSameLine
{
   return( NO);
}


- (BOOL) isNewline
{
   return( YES);
}


- (NSUInteger) numberOfNewlines
{
   return( 1);
}


- (NSUInteger) tokenType
{
   return( MulleCppSingleNewlineTokenType);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   [s appendFormat:@" '\\n'"];
}


- (NSUInteger) fputs:(FILE *) fp
{
   fputc( '\n', fp);
   return( 0);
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

static MulleCppSimpleToken   *simpleTokenWithOpcode( lexer_code_t code)
{
   MulleCppSimpleToken   *token;
   unsigned int          index;

   NSCParameterAssert( ! lexer_code_is_state_or_error( code));

   index = lexer_code_get_index( code);
   if( index >= 256)
      return( nil);

   token = Self.simpleToken[ index];
   if( ! token)
   {
      [Self.classSimple class]; // ensure + initialize has run

      token                    = NSAllocateObject( Self.classSimple, 0, NULL);
      token->_code           = code;
      Self.simpleToken[ index] = token;
   }
   return( token);
}

+ (instancetype) newWithOpcode:(lexer_code_t) code
{
   return( [simpleTokenWithOpcode( code) retain]);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   NSParameterAssert( ! _lexer_has_continuations( l));

   return( [simpleTokenWithOpcode( _lexer_get_code( l)) retain]);
}

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   return( self);
}


- (id) copy
{
   return( _mulle_objc_object_retain( self, (mulle_objc_methodid_t) _cmd, NULL));
}


- (id) retain
{
   return( _mulle_objc_object_retain( self, (mulle_objc_methodid_t) _cmd, NULL));
}


- (lexer_code_t) tokenCode
{
   return( _code);
}


- (NSUInteger) tokenType
{
   return( MulleCppSimpleTokenType);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   if( ! lexer_code_is_operator( _code))
   {
      if( lexer_code_is_printable( _code))
         [s appendFormat:@" '%c'", (int) lexer_code_get_value( _code)];
      else
         [s appendFormat:@" %d", (int) lexer_code_get_value( _code)];
   }
}


- (NSUInteger) fputs:(FILE *) fp
{
   char   *s;

   assert( ! lexer_code_is_state( _code));
   assert( ! lexer_code_is_error( _code));

   if( lexer_code_is_operator( _code))
   {
      s = lexer_operator_code_c_string_description( (enum lexer_operator_code) _code);
      fputs( s, fp);
   }
   else
      fputc( lexer_code_get_value( _code), fp);
   return( 0);
}


- (void) fputsRaw:(FILE *) fp
{
   [self fputs:fp];
}


- (NSString *) description
{
   char           *s;
   char   c;

   if( lexer_code_is_operator( _code))
   {
      s = lexer_operator_code_c_string_description( (enum lexer_operator_code) _code);
      return( [NSString stringWithUTF8String:s]);
   }

   c = lexer_code_get_value( _code);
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



- (void) dealloc
{
   _lexer_rangearray_done( &_ranges);

   [super dealloc]; // call anywhere you like
}


- (id) copy
{
   MulleCppToken  *clone;

   clone = [[self class] newWithLexerRangesToCopy:&self->_ranges
                                           object:self->_object];
   return( clone);
}


+ (instancetype) newWithLexerRangesToCopy:(struct lexer_rangearray *) array
                                   object:(id) object
{
   MulleCppLexerRangesToken   *token;
   size_t                     n;
   size_t                     length;
   char               *bytes;

   length = lexer_rangearray_get_length( array);
   token  = NSAllocateObject( self, length, NULL);
   bytes  = MulleObjCInstanceGetExtraBytes( token);
   lexer_rangearray_get_bytes( array, bytes, length);

   _lexer_rangearray_init( &token->_ranges, 1, MulleObjCInstanceGetAllocator( token));
   _lexer_rangearray_add( &token->_ranges, lexer_range_make( bytes, length));

   token->_object = [object copy];

   return( token);
}


+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) array
                             object:(id) object
{
   MulleCppLexerRangesToken   *token;
   size_t                     n;

   token = NSAllocateObject( self, 0, NULL);

   token->_object = [object copy];

   n = lexer_rangearray_get_count( array);
   _lexer_rangearray_init( &token->_ranges, n, MulleObjCInstanceGetAllocator( token));
   _lexer_rangearray_add_rangearray( &token->_ranges, array);

   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   NSParameterAssert( ! [self conformsToProtocol:@protocol( MulleCppReuseableToken)]);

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


- (NSUInteger) numberOfNewlines
{
   unsigned int   n;

   n = lexer_rangearray_get_count( &_ranges);
   return( n ? n - 1 : 0);
}


- (void) addDescriptionToLexerRanges:(struct lexer_rangearray *) array
                                 tmp:(struct mulle_utf8data) tmp
{
   struct mulle_utf8data   utf8_data;

   if( ! _lexer_rangearray_get_count( &_ranges))
   {
      utf8_data = MulleStringUTF8Data( [self description], tmp);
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
   auto char          buf1[ 128];
   auto char          buf2[ 128];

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
   struct mulle_utf8data      utf8_data;
   auto char          buf1[ 128];
   auto char          buf2[ 128];

   _lexer_rangearray_init( &array, 2, NULL);
   [left addDescriptionToLexerRanges:&array
                                  tmp:mulle_utf8data_make( buf1, sizeof( buf1))];

   utf8_data = MulleStringUTF8Data( [right object],
                                       mulle_utf8data_make( buf2, sizeof( buf2)));
   _lexer_rangearray_add( &array, lexer_range_make( utf8_data.characters,
                                                    utf8_data.length));

   token = [[self newWithLexerRangesToCopy:&array
                                    object:nil] autorelease];
   _lexer_rangearray_done( &array);

   return( token);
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


- (NSUInteger) fputs:(FILE *) fp
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;
   unsigned int                        n;

   rover = lexer_rangearray_enumerate( &_ranges);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
      fwrite( range.start, 1, (int) (range.end - range.start), fp);
   lexer_rangearrayenumerator_done( &rover);

   n = lexer_rangearray_get_count( &_ranges);
   return( n - 1);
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

+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) ranges
                               code:(lexer_code_t) code
{
   MulleCppGenericToken   *token;

   NSParameterAssert( code);

   token = [super newWithLexerRanges:ranges
                              object:nil];
   token->_code = code;
   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppGenericToken  *token;

   token = [self newWithLexerRanges:_lexer_get_ranges( l)
                               code:_lexer_get_code( l)];
   return( token);
}


+ (instancetype) newWithObject:(id) object
                          code:(lexer_code_t) code
{
   MulleCppGenericToken   *token;

   NSParameterAssert( code);

   token        = [super newWithObject:object];
   token->_code = code;
   return( token);
}


+ (instancetype) newWithOpcode:(lexer_code_t) code
{
   MulleCppGenericToken   *token;

   token        = NSAllocateObject( self, 0, NULL);
   token->_code = code;

   return( token);
}


- (instancetype) reuseWithLexer:(struct lexer *) l
{
   NSParameterAssert( [self conformsToProtocol:@protocol( MulleCppReuseableToken)]);

   self        = [super reuseWithLexer:l];
   self->_code = _lexer_get_code( l);

   return( self);
}


- (NSUInteger) tokenType
{
   return( MulleCppGenericTokenType);
}


- (lexer_code_t) tokenCode
{
   return( self->_code);
}


- (BOOL) isNumber
{
   return( lexer_code_is_number( self->_code));
}


- (BOOL) isSpace
{
   return( lexer_code_is_space( self->_code));
}


- (BOOL) isSameLine
{
   return( ! lexer_code_is_newline( self->_code));
}


- (BOOL) isNewline
{
   return( lexer_code_is_newline( self->_code));
}


- (NSString *) description
{
   char   *s;

   if( lexer_code_is_operator( self->_code))
   {
      // TODO: use switch and static strings ?
      s = lexer_operator_code_c_string_description( self->_code);
      return( [NSString stringWithUTF8String:s]);
   }

   if( lexer_code_is_space( self->_code))
      return( @" "); // collapse multiple whitespace into 1
   return( [super description]);
}

@end


@implementation MulleCppNumberToken

- (lexer_code_t) tokenCode
{
   return( lexer_number);
}


- (NSUInteger) tokenType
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
   char   *end;
   char   buf[ 256];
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
   char   *end;
   char   buf[ 256];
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


- (lexer_code_t) tokenCode
{
   return( lexer_integer);
}


- (NSUInteger) tokenType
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
   char   *end;
   char   *s;
   char   buf[ 256];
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


- (lexer_code_t) tokenCode
{
   return( lexer_characters);
}


- (NSUInteger) tokenType
{
   return( MulleCppCharactersTokenType);
}


- (BOOL) isCharacters
{
   return( YES);
}

// Sort of YES, but... NO
//- (BOOL) isNumber
//{
//   return( YES);
//}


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

// Running through Foundation.h and all includes, that's the top 10 identifier
// statistics:
// 4263 : struct
// 3352 : void
// 1834 : int
// 1830 : return
// 1819 : static
// 1814 : inline
// 928 : id
// 902 : unsigned
// 877 : array
// 832 : sizeof
//
// That's 18451 of 58180 identifiers, so caching those could be helpful
// Top 25 would be 26493 out of 58180, hmm
// Top 25 would be 26493 out of 58180, hmm
// Top 50 would be 32710 out of 58180, hmm
// Top 64 would be 34811 out of 58180, hmm
//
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


- (lexer_code_t) tokenCode
{
   return( lexer_identifier);
}


- (NSUInteger) tokenType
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


- (NSUInteger) fputs:(FILE *) fp
{
   return( [self->_object fputs:fp]);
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


- (lexer_code_t) tokenCode
{
   return( lexer_string);
}


- (NSUInteger) tokenType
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
   char             *buf;
   char             *dst;
   char             *s;
   char             *sentinel;
   char             c;
   NSString                 *string;

   string = [self object];  // unlazy for subclasses
   length = [string mulleUTF8StringLength];
   if( ! length)
      return( @"\\\"\\\"");

   allocator = MulleObjCInstanceGetAllocator( self);
   buf       = (char *) mulle_allocator_malloc( allocator, length * 3 + 2 * 2 + 1);

   // place source in the back of our buffer
   // then quote from the start
   s      = &buf[ length * 2 + 2 * 2 + 1];
   dst    = buf;

   [string mulleGetUTF8Characters:s
                        maxLength:length];

   *dst++ = '\\';
   *dst++ = '\"';
   dst    = MulleUTF8StringEscape( s, length, dst);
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


- (NSUInteger) fputs:(FILE *) fp
{
   NSUInteger   suppressedNewlines;

   fputc( '"', fp);
   suppressedNewlines = [[self object] fputs:fp];  // unlazy for subclasses, sublasses could
                              // override this though, if they weren't too
                              // lazy :)
   fputc( '"', fp);
   return( suppressedNewlines);
}


- (void) fputsRaw:(FILE *) fp
{
   fputc( '"', fp);
   [[self object] fputsRaw:fp];  // unlazy for subclasses
   fputc( '"', fp);
}

@end


@implementation MulleCppMultilineCommentToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppMultilineCommentToken   *token;

   token = [super newWithLexer:l];
   token->_numberOfExtraNewlines = _lexer_get_extra_newlines( l);

   return( token);
}


+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) ranges
              numberOfExtraNewlines:(NSUInteger) lines
{
   MulleCppMultilineCommentToken  *token;

   NSParameterAssert( _lexer_rangearray_get_count( ranges) == 1);
   token = [super newWithLexerRanges:ranges
                              object:nil];
   token->_numberOfExtraNewlines = lines;

   return( token);
}


- (NSUInteger) numberOfExtraNewlines
{
   return( self->_numberOfExtraNewlines);
}


- (lexer_code_t) tokenCode
{
   return( lexer_multiline_comment);
}


- (BOOL) isSpace
{
   return( YES);
}

- (BOOL) isSameLine
{
   return( NO);
}

- (BOOL) isNewLine
{
   return( YES);  // hmm
}

@end


/*
 * REUSE TOKENS
 *
 * Initially created with +new, so we need an init that produces
 * a reusable token.
 */
PROTOCOLCLASS_IMPLEMENTATION( MulleCppReuseableToken)

#ifdef DEBUG
- (id) retain
{
   abort();
   return( nil);
}

- (id) autorelease
{
   abort();
   return( nil);
}

#endif

PROTOCOLCLASS_END()


@implementation MulleCppReuseGenericToken

- (id) copy
{
   id   clone;

   clone = [MulleCppGenericToken newWithLexerRanges:&self->_ranges
                                             code:self->_code];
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
   self->_numberOfExtraNewlines = _lexer_get_extra_newlines( l);
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppMultilineCommentToken newWithLexerRanges:&self->_ranges
                                       numberOfExtraNewlines:self->_numberOfExtraNewlines];
   return( clone);
}

@end


@implementation MulleCppReuseGenericLexerToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   self->_lexer  = l;
   return( self);
}


- (lexer_code_t) tokenCode
{
   return( _lexer_get_code( self->_lexer));
}


- (NSUInteger) line
{
   return( _lexer_get_start_line( self->_lexer));
}


- (BOOL) isNumber
{
   return( lexer_code_is_number( _lexer_get_code( self->_lexer)));
}


- (BOOL) isSpace
{
   return( lexer_code_is_space( _lexer_get_code( self->_lexer)));
}


- (BOOL) isNewline
{
   return( lexer_code_is_newline( _lexer_get_code( self->_lexer)));
}

- (BOOL) isSameline
{
   return( ! lexer_code_is_newline( _lexer_get_code( self->_lexer)));
}


- (NSUInteger) tokenType
{
   return( MulleCppGenericTokenType);
}


- (void) appendToDebugDescription:(NSMutableString *) s
{
   [s appendString:@" "];
   lexer_rangearray_append_debug_description( &self->_lexer->token.ranges, s);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppGenericToken newWithLexer:self->_lexer];
   return( clone);
}


- (NSUInteger) fputs:(FILE *) fp
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  range;
   struct lexer_rangearray             *array;
   unsigned int                        n;

   array = _lexer_get_ranges( _lexer);
   rover = lexer_rangearray_enumerate( array);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
      fwrite( range.start, 1, (int) (range.end - range.start), fp);
   lexer_rangearrayenumerator_done( &rover);

   n =  _lexer_rangearray_get_count( array);
   return( n - 1);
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
