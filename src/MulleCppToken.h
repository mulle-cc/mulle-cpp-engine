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
#ifdef __has_include
# if __has_include( "NSObject.h")
#  import "NSObject.h"
# endif
#endif

#import "import.h"

enum MulleCppTokenType
{
   MulleCppIdentifierTokenType,
   MulleCppStringTokenType,
   MulleCppCharactersTokenType,
   MulleCppNumberTokenType,
   MulleCppIntegerTokenType,
   MulleCppGenericTokenType,
   MulleCppSimpleTokenType
};


@class MulleCppReuseCharactersToken;
@class MulleCppReuseGenericToken;
@class MulleCppReuseIdentifierToken;
@class MulleCppReuseIntegerToken;
@class MulleCppReuseNumberToken;
@class MulleCppReuseSimpleToken;
@class MulleCppReuseStringToken;
@class MulleCppReuseGenericLexerToken;


// format for reusable token
struct MulleCppReuseTokens
{
   MulleCppReuseCharactersToken    *characters;
   MulleCppReuseGenericToken       *generic; // extra special
   MulleCppReuseIdentifierToken    *identifier;
   MulleCppReuseIntegerToken       *integer;
   MulleCppReuseNumberToken        *number;
   MulleCppReuseSimpleToken        *simple;
   MulleCppReuseStringToken        *string;
   MulleCppReuseGenericLexerToken  *lexer;
};



@interface MulleCppToken : NSObject < NSCopying>
{
@public
   NSUInteger   line;
}

+ (instancetype) reusableTokenWithLexer:(struct lexer *) l
                            reuseTokens:(struct MulleCppReuseTokens *) reuse
                        allowLexerToken:(BOOL) allowLexerToken;

+ (instancetype) newWithLexer:(struct lexer *) l;
+ (instancetype) newWithLexerToken:(struct lexer_token *) t;
+ (instancetype) newWithLexerToken:(struct lexer_token *) l
                              hash:(NSUInteger) hash;

@property( assign) NSUInteger   line;

- (enum MulleCppTokenType) tokenType;

- (lexer_opcode_t) opcode;
- (id) object;

- (BOOL) isSpace;
- (BOOL) isIdentifier;
- (BOOL) isNumber;
- (BOOL) isString;

@end

@interface MulleCppObjectToken : MulleCppToken
{
   NSObject <NSCopying>    *_object;
}

+ (instancetype) newWithLine:(NSUInteger) line
                      object:(NSObject <NSCopying> *) obj;
@end



@interface MulleCppStringToken : MulleCppObjectToken
@end


@interface MulleCppIdentifierToken : MulleCppObjectToken

- (MulleCppStringToken *) stringize;

@end


@interface MulleCppNumberToken : MulleCppObjectToken
@end


@interface MulleCppIntegerToken : MulleCppObjectToken
@end


@interface MulleCppCharactersToken : MulleCppObjectToken
@end


// has no character data
@interface MulleCppSimpleToken : MulleCppToken
{
   lexer_opcode_t  _opcode;
}
@end


@interface MulleCppGenericToken : MulleCppToken
{
   struct lexer_token   _token;
   NSUInteger           _hash;
}
@end


//
// same as superclasses, but ensure, that you can only copy the token not
// retain it (at least in -O0)
//
PROTOCOLCLASS_INTERFACE0( MulleCppReuseableToken)

- (instancetype) reuseWithLexer:(struct lexer *) l;

PROTOCOLCLASS_END()


@interface MulleCppReuseCharactersToken : MulleCppCharactersToken <MulleCppReuseableToken>
@end
@interface MulleCppReuseIdentifierToken : MulleCppIdentifierToken <MulleCppReuseableToken>
@end
@interface MulleCppReuseIntegerToken    : MulleCppIntegerToken <MulleCppReuseableToken>
@end
@interface MulleCppReuseNumberToken     : MulleCppNumberToken <MulleCppReuseableToken>
@end
@interface MulleCppReuseStringToken     : MulleCppStringToken <MulleCppReuseableToken>
@end

@interface MulleCppReuseGenericToken    : MulleCppGenericToken <MulleCppReuseableToken>
@end
@interface MulleCppReuseSimpleToken     : MulleCppSimpleToken <MulleCppReuseableToken>
@end

//
// the generic reference reuse token is exta special, as it is just a wrapper
// around the lexer, its state will change when the next token is lexed,
// the next lexed token may not be a generic token at all so, look at it
//
@interface MulleCppReuseGenericLexerToken : MulleCppToken <MulleCppReuseableToken>
{
   struct lexer   *_lexer;
}
@end



static inline void   _MulleCppReuseTokensInit( struct MulleCppReuseTokens *p)
{
   p->characters = [MulleCppReuseCharactersToken new];
   p->generic    = [MulleCppReuseGenericToken new];
   p->identifier = [MulleCppReuseIdentifierToken new];
   p->integer    = [MulleCppReuseIntegerToken new];
   p->number     = [MulleCppReuseNumberToken new];
   p->simple     = [MulleCppReuseSimpleToken new];
   p->string     = [MulleCppReuseStringToken new];
   p->lexer      = [MulleCppReuseGenericLexerToken new];
}


static inline void   MulleCppReuseTokensDone( struct MulleCppReuseTokens *p)
{
   if( p)
   {
     [p->characters release];
     [p->generic release];
     [p->identifier release];
     [p->integer release];
     [p->number release];
     [p->simple release];
     [p->string release];
     [p->lexer release];
   }
}


