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
} Self;


+ (void) initialize
{
   if( Self.classIdentifier)
      return;

   Self.classIdentifier = MulleObjCLookupClassByClassID( @selector( MulleCppIdentifierToken));
   Self.classString     = MulleObjCLookupClassByClassID( @selector( MulleCppStringToken));
   Self.classNumber     = MulleObjCLookupClassByClassID( @selector( MulleCppNumberToken));
   Self.classInteger    = MulleObjCLookupClassByClassID( @selector( MulleCppIntegerToken));
   Self.classCharacters = MulleObjCLookupClassByClassID( @selector( MulleCppCharactersToken));
   Self.classGeneric    = MulleObjCLookupClassByClassID( @selector( MulleCppGenericToken));
   Self.classSimple     = MulleObjCLookupClassByClassID( @selector( MulleCppSimpleToken));
}


+ (instancetype) reusableTokenWithLexer:(struct lexer *) l
                            reuseTokens:(struct MulleCppReuseTokens *) reuse
                        allowLexerToken:(BOOL) allowLexerToken
{
   MulleCppToken <MulleCppReuseableToken>   *token;

   NSParameterAssert( [reuse->identifier isKindOfClass:[MulleCppReuseIdentifierToken class]]);

   switch( l->token.opcode)
   {
   case identifier : token = reuse->identifier; break;
   case string     : token = reuse->string; break;
   case number     : token = reuse->number; break;
   case integer    : token = reuse->integer; break;
   case characters : token = reuse->characters; break;
   case whitespace :
   case multiline_comment : // basically also whitespace for the sake of parsing
   case eol_comment :       // also whitespace ?
      token = nil;
      break;

   case eof        : return( nil);
   default         : token = reuse->simple; break;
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
   case identifier :
      token = [Self.classIdentifier newWithLexer:l];
      break;

   case string     :
      token = [Self.classString newWithLexer:l];
      break;

   case number     :
      token = [Self.classNumber newWithLexer:l];
      break;

   case integer    :
      token = [Self.classInteger newWithLexer:l];
      break;

   case characters :
      token = [Self.classCharacters newWithLexer:l];
      break;

   case whitespace :
   case multiline_comment : // basically also whitespace for the sake of parsing
   case eol_comment :       // also whitespace ?
      token = nil;
      break;

   case eof        : return( nil);

   default :
      // should maybe preserve lexer range too ? possibly
      // just use Generic!
      token = [Self.classSimple newWithLexer:l];
      break;
   }
   if( ! token)
      token = [Self.classGeneric newWithLexer:l];
   return( token);
}


+ (instancetype) newWithLexerToken:(struct lexer_token *) t
                              hash:(NSUInteger) hash
{
   struct lexer   lexer;

   lexer.token = *t;
   lexer.hash  = hash;
   return( [self newWithLexer:&lexer]);
}


+ (instancetype) newWithLexerToken:(struct lexer_token *) t
{
   struct lexer   lexer;

   lexer.token = *t;
   lexer.hash  = 0;
   return( [self newWithLexer:&lexer]);
 }


- (enum MulleCppTokenType) tokenType
{
   abort();
   return( 0);
}


- (lexer_opcode_t) opcode
{
   abort();
   return( unknown);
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


- (id) object
{
   return( nil);
}

- (void) appendDebugDescription:(NSMutableString *) s
{
}

- (id) copy
{
   id  clone;

   clone = NSCopyObject( self, 0, NULL);
   return( clone);
}


- (NSString *) description
{
   auto char   buf[ 128];
   NSString    *description;
   size_t      len;

   len         = lexer_opcode_c_string_description( [self opcode], buf, sizeof( buf));
   description = [NSString stringWithFormat:@"%.*s", (int) len, (char *) buf];

   return( description);
}


- (NSString *) debugDescription
{
   auto char         buf[ 128];
   NSMutableString   *description;
   size_t            len;

   len         = lexer_opcode_c_string_description( [self opcode], buf, sizeof( buf));
   description = [NSMutableString stringWithFormat:@"[#%ld Opcode=%.*s", [self line], (int) len, (char *) buf];
   [self appendDebugDescription:description];
   [description appendString:@"]"];

   return( description);
}

@end


@implementation MulleCppObjectToken

+ (instancetype) newWithLine:(NSUInteger) line
                      object:(NSObject <NSCopying> *) obj
{
   MulleCppObjectToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_line   = line;
   token->_object = [obj copy];

   return( token);
}


- (id) object
{
   return( _object);
}

- (void) dealloc
{
   [_object release];
   [super dealloc]; // call anywhere you like
}


- (id) copy
{
   MulleCppObjectToken  *clone;

   clone          = NSCopyObject( self, 0, NULL);
   clone->_object = [clone->_object copy];
   return( clone);
}


- (NSString *) description
{
   NSString    *description;

   description = [NSString stringWithFormat:@"%@", [self object]];

   return( description);
}

@end


@implementation MulleCppIdentifierToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppIdentifierToken  *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_line   = _lexer_get_start_line( l);
   token->_object = [NSString newWithLexerRangeArray:_lexer_get_ranges( l)
                                                hash:l->hash
                                           allocator:NULL];
   return( token);
}


- (lexer_opcode_t) opcode
{
   return( identifier);
}

- (enum MulleCppTokenType) tokenType
{
   return( MulleCppIdentifierTokenType);
}

- (BOOL) isIdentifier
{
   return( YES);
}

- (void) appendDebugDescription:(NSMutableString *) s
{
   [s appendString:@" "];
   [s appendString:[_object debugDescription]];
}

- (MulleCppStringToken *) stringize
{
   return( [[MulleCppStringToken newWithLine:self->_line
                                      object:self->_object] autorelease]);
}

@end


@implementation MulleCppCharactersToken

static uint32_t   characters_from_lexer_rangearray( struct lexer_rangearray *array)
{
   mulle_utf8_t             buf[ 256];
   uint32_t                 u32;
   unsigned int             c;
   mulle_utf8_t             *s;
   mulle_utf8_t             *end;
   size_t                   n;

   n   = _lexer_rangearray_get_bytes( array, buf, sizeof( buf));
   u32 = 0;
   end = &buf[ n];
   for( s = buf; s < end; s++)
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

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppCharactersToken  *token;
   unsigned long            u32;

   u32 = characters_from_lexer_rangearray( _lexer_get_ranges( l));

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [[NSNumber alloc] initWithUnsignedLong:u32];
   token->_line   = _lexer_get_start_line( l);
   return( token);
}


- (lexer_opcode_t) opcode
{
   return( characters);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppCharactersTokenType);
}

- (BOOL) isNumber
{
   return( YES);
}

- (void) appendDebugDescription:(NSMutableString *) s
{
   [s appendString:@" "];
   [s appendString:[_object description]];
}

@end


@implementation MulleCppStringToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppStringToken   *token;

   assert( l->hash == 0); // should only be non-zero, if the lexer really
                          // computes a hash for strings now
   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [NSString newWithLexerRangeArray:_lexer_get_ranges( l)
                                                hash:l->hash
                                           allocator:NULL];
   token->_line   = _lexer_get_start_line( l);
   return( token);
}

- (lexer_opcode_t) opcode
{
   return( string);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppStringTokenType);
}


- (BOOL) isString
{
   return( YES);
}


- (void) appendDebugDescription:(NSMutableString *) s
{
   [s appendString:@" "];
   [s appendString:[_object debugDescription]];
}

@end


@implementation MulleCppNumberToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   double                ld;
   mulle_utf8_t          *end;
   mulle_utf8_t          buf[ 256];
   MulleCppNumberToken   *token;
   size_t                n;

   n  = _lexer_rangearray_get_bytes( _lexer_get_ranges( l), buf, sizeof( buf));
   ld = strtold( (char *) buf, (char **) &end);
   if( end - buf != n)
      return( nil);

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [[NSNumber alloc] initWithLongDouble:ld];
   token->_line   = _lexer_get_start_line( l);
   return( token);
}


- (lexer_opcode_t) opcode
{
   return( number);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppNumberTokenType);
}


- (BOOL) isNumber
{
   return( YES);
}


- (void) appendDebugDescription:(NSMutableString *) s
{
   [s appendString:@" "];
   [s appendString:[_object description]];
}

@end


@implementation MulleCppIntegerToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppIntegerToken   *token;
   mulle_utf8_t           buf[ 256];
   long long              ll;
   size_t                 n;
   mulle_utf8_t           *end;

   n       = _lexer_rangearray_get_bytes( _lexer_get_ranges( l), buf, sizeof( buf));
   buf[ n] = 0;
   ll      = strtoll( (char *) buf, (char **) &end, 0);
   if( end - buf != n)
      return( nil);

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [[NSNumber alloc] initWithLongLong:ll];
   token->_line   = _lexer_get_start_line( l);
   return( token);
}


- (lexer_opcode_t) opcode
{
   return( integer);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppIntegerTokenType);
}


- (BOOL) isNumber
{
   return( YES);
}


- (void) appendDebugDescription:(NSMutableString *) s
{
   [s appendString:@" "];
   [s appendString:[_object description]];
}

@end


// has no character data
@implementation MulleCppSimpleToken

+ (instancetype) newWithLine:(NSUInteger) line
                      opcode:(lexer_opcode_t) opcode
{
   MulleCppSimpleToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_line   = line;
   token->_opcode = opcode;

   return( token);
}


+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppSimpleToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_opcode = _lexer_get_opcode( l);
   token->_line   = _lexer_get_start_line( l);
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

@end


@implementation MulleCppGenericToken

+ (instancetype) newWithLine:(NSUInteger) line
                        hash:(NSUInteger) hash
                      ranges:(struct lexer_rangearray *) array
{
   MulleCppGenericToken   *token;
   size_t                 n;

   token          = NSAllocateObject( self, 0, NULL);
   token->_line   = line;
   token->_hash   = hash;

   n = lexer_rangearray_get_count( array);
   _lexer_rangearray_init( &token->_token.ranges, n, MulleObjCInstanceGetAllocator( token));
   _lexer_rangearray_add_rangearray( &token->_token.ranges, array);

   return( token);
}

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppGenericToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_line   = _lexer_get_start_line( l);
   token->_hash   = l->hash;
   _lexer_token_copy( &token->_token, &l->token, MulleObjCInstanceGetAllocator( token));

   return( token);
}

+ (instancetype) newWithLexerToken:(struct lexer_token *) t
                              hash:(NSUInteger) hash;
{
   MulleCppGenericToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_line   = t->line;
   token->_hash   = hash;
   _lexer_token_copy( &token->_token, t, MulleObjCInstanceGetAllocator( token));

   return( token);
}

- (void) dealloc
{
   _lexer_token_done( &_token);

   [super dealloc]; // call anywhere you like
}


- (lexer_opcode_t) opcode
{
   return( _token.opcode);
}


- (enum MulleCppTokenType) tokenType
{
   return( MulleCppGenericTokenType);
}


- (BOOL) isSpace
{
   return( lexer_opcode_is_space( _token.opcode));
}


static void   lexer_rangearray_append_debug_description( struct lexer_rangearray *array,
                                                         NSMutableString *s)
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  *range;

   rover = lexer_rangearray_enumerate( array);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
      [s appendFormat:@" \"%.*s\"", (int) (range->end - range->start),
                                    (char *) range->start];
   lexer_rangearrayenumerator_done( &rover);
}

- (void) appendDebugDescription:(NSMutableString *) s
{
   lexer_rangearray_append_debug_description( &_token.ranges, s);
}

@end


PROTOCOLCLASS_IMPLEMENTATION( MulleCppReuseableToken)

- (id) retain
{
   abort();
   return( nil);
}

PROTOCOLCLASS_END()



@implementation MulleCppReuseCharactersToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   uint32_t   u32;

   u32 = characters_from_lexer_rangearray( _lexer_get_ranges( l));

   [self->_object autorelease];
   self->_object = [[NSNumber alloc] initWithUnsignedLong:u32];
   self->_line   = _lexer_get_start_line( l);
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppCharactersToken newWithLine:self->_line
                                         object:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseGenericToken

- (id) init
{
   _lexer_rangearray_init( &self->_token.ranges, 0, MulleObjCInstanceGetAllocator( self));
   return( self);
}


- (instancetype) reuseWithLexer:(struct lexer *) l
{
   self->_line   = _lexer_get_start_line( l);
   self->_hash   = l->hash;

   _lexer_rangearray_reset( &self->_token.ranges);
   _lexer_rangearray_add_rangearray( &self->_token.ranges, _lexer_get_ranges( l));

   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppGenericToken newWithLine:self->_line
                                        hash:self->_hash
                                      ranges:&self->_token.ranges];
   return( clone);
}

@end


@implementation MulleCppReuseIdentifierToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   self->_line   = _lexer_get_start_line( l);
   [self->_object autorelease];
   self->_object = [NSString newWithLexerRangeArray:_lexer_get_ranges( l)
                                               hash:l->hash
                                          allocator:NULL];
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppIdentifierToken newWithLine:self->_line
                                         object:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseIntegerToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   mulle_utf8_t   buf[ 256];
   long long      ll;
   size_t         n;
   mulle_utf8_t   *end;

   n  = _lexer_rangearray_get_bytes( _lexer_get_ranges( l), buf, sizeof( buf));
   ll = strtoll( (char *) buf, (char **) &end, 0);
   if( end - buf != n)
      return( nil);

   [self->_object autorelease];
   self->_object = [[NSNumber alloc] initWithLongLong:ll];
   self->_line   = _lexer_get_start_line( l);
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppIntegerToken newWithLine:self->_line
                                      object:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseNumberToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   double                ld;
   mulle_utf8_t          *end;
   mulle_utf8_t          buf[ 256];
   size_t                n;

   n  = _lexer_rangearray_get_bytes( _lexer_get_ranges( l), buf, sizeof( buf));
   ld = strtold( (char *) buf, (char **) &end);
   if( end - buf != n)
      return( nil);

   [self->_object autorelease];
   self->_object = [[NSNumber alloc] initWithLongDouble:ld];
   self->_line   = _lexer_get_start_line( l);
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppNumberToken newWithLine:self->_line
                                     object:self->_object];
   return( clone);
}

@end


@implementation MulleCppReuseSimpleToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   self->_opcode = _lexer_get_opcode( l);
   self->_line   = _lexer_get_start_line( l);
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppSimpleToken newWithLine:self->_line
                                     opcode:self->_opcode];
   return( clone);
}

@end


@implementation MulleCppReuseStringToken

- (instancetype) reuseWithLexer:(struct lexer *) l
{
   self->_line   = _lexer_get_start_line( l);
   [self->_object autorelease];
   self->_object = [NSString newWithLexerRangeArray:_lexer_get_ranges( l)
                                               hash:l->hash
                                          allocator:NULL];
   return( self);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppStringToken newWithLine:self->_line
                                     object:self->_object];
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


- (void) appendDebugDescription:(NSMutableString *) s
{
   lexer_rangearray_append_debug_description( &self->_lexer->token.ranges, s);
}


- (id) copy
{
   id   clone;

   clone = [MulleCppGenericToken newWithLexer:self->_lexer];
   return( clone);
}

@end
