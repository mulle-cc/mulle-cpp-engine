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
   Self.classIdentifier = [MulleCppIdentifierToken class];
   Self.classString     = [MulleCppStringToken class];
   Self.classNumber     = [MulleCppNumberToken class];
   Self.classInteger    = [MulleCppIntegerToken class];
   Self.classCharacters = [MulleCppCharactersToken class];
   Self.classGeneric    = [MulleCppGenericToken class];
   Self.classSimple     = [MulleCppSimpleToken class];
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


- (BOOL) isNotEOF
{
   return( YES);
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


@implementation MulleCppIdentifierToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppIdentifierToken  *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_line   = l->token.line;
   token->_object = [NSString newWithLexerRangeArray:&l->token.ranges
                                                hash:l->hash
                                           allocator:NULL];
   return( token);
}

- (void) dealloc
{
   [_object release];
   [super dealloc]; // call anywhere you like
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

@end


@implementation MulleCppCharactersToken

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppCharactersToken  *token;
   mulle_utf8_t             buf[ 256];
   uint32_t                 u32;
   unsigned int             c;
   mulle_utf8_t             *s;
   mulle_utf8_t             *end;
   size_t                   n;

   n   = _lexer_rangearray_get_bytes( &l->token.ranges, buf, sizeof( buf));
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

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [[NSNumber alloc] initWithUnsignedLong:u32];
   token->_line   = l->token.line;
   return( token);
}


- (void) dealloc
{
   [_object release];
   [super dealloc]; // call anywhere you like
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
   token->_object = [NSString newWithLexerRangeArray:&l->token.ranges
                                                hash:l->hash
                                           allocator:NULL];
   token->_line   = l->token.line;
   return( token);
}

- (void) dealloc
{
   [_object release];
   [super dealloc]; // call anywhere you like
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

   n  = _lexer_rangearray_get_bytes( &l->token.ranges, buf, sizeof( buf));
   ld = strtold( (char *) buf, (char **) &end);
   if( end - buf != n)
      return( nil);

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [[NSNumber alloc] initWithLongDouble:ld];
   token->_line   = l->line;
   return( token);
}

- (void) dealloc
{
   [_object release];
   [super dealloc]; // call anywhere you like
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

   n  = _lexer_rangearray_get_bytes( &l->token.ranges, buf, sizeof( buf));
   ll = strtoll( (char *) buf, (char **) &end, 0);
   if( end - buf != n)
      return( nil);

   token          = NSAllocateObject( self, 0, NULL);
   token->_object = [[NSNumber alloc] initWithLongLong:ll];
   token->_line   = l->line;
   return( token);
}

- (void) dealloc
{
   [_object release];
   [super dealloc]; // call anywhere you like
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

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppSimpleToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_opcode = l->token.opcode;
   token->_line   = l->token.line;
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

+ (instancetype) newWithLexer:(struct lexer *) l
{
   MulleCppGenericToken   *token;

   token          = NSAllocateObject( self, 0, NULL);
   token->_line   = l->token.line;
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

- (void) appendDebugDescription:(NSMutableString *) s
{
   struct lexer_rangearrayenumerator   rover;
   struct lexer_range                  *range;

   rover = lexer_rangearray_enumerate( &_token.ranges);
   while( _lexer_rangearrayenumerator_next( &rover, &range))
      [s appendFormat:@" \"%.*s\"", (int) (range->end - range->start),
                                    (char *) range->start];
   lexer_rangearrayenumerator_done( &rover);
}

@end
