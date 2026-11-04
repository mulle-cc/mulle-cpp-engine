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


/*
 * Can not be used in multithreaded scenarios, because there is
 * no locking and some of the tokens are sorta singletons
 */
enum MulleCppTokenType
{
   MulleCppIdentifierTokenType,
   MulleCppStringTokenType,
   MulleCppCharactersTokenType,
   MulleCppNumberTokenType,
   MulleCppIntegerTokenType,
   MulleCppGenericTokenType,
   MulleCppSimpleTokenType,
   MulleCppSingleSpaceTokenType,
   MulleCppSingleNewlineTokenType
};


/*
   Concrete classes and their meanings.

   Most tokens have ranges, which point to lexer text. The lexer text
   is considered read-only and static.

   Multiline comments are special, as they contain newlines that are not
   part of the ranges. In fact a multiline comment only has one range
   as there are no continuations in a comment.

   Many objects can transform the lexed text contained in the ranges
   into the appropriate Objective-C object (NSString, NSNumber).

   NSString produced by these tokens are special, as they reference the
   lexer range for storage. You can eventually recover the range from
   them. MulleCppIdentifierToken therefore stores no ranges by itself but
   keeps them in a special NSString class.

   MulleCppSimpleToken do not store any lexer information except the
   code (lossy).

   Class                            | Ranges | Extra Nl | Object |
   ---------------------------------|--------|----------|--------|
   MulleCppCharactersToken          |   YES  |    NO    |   YES  |
   MulleCppGenericToken             |   YES  |    NO    |   NO   |
   MulleCppIdentifierToken          |   NO   |    NO    |   YES  |
   MulleCppMultilineCommentToken    |   YES  |    YES   |   YES  |
   MulleCppIntegerToken             |   YES  |    NO    |   YES  |
   MulleCppNumberToken              |   YES  |    NO    |   YES  |
   MulleCppSimpleToken              |   NO   |    NO    |   NO   |
   MulleCppStringToken              |   NO*  |    YES   |   YES  |
   MulleCppGenericLexerToken        |   YES  |    NO    |   NO   |
   MulleCppSingleSpaceToken         |   NO   |    NO    |   NO   |
   MulleCppSingleNewlineToken       |   NO   |    NO    |   NO   |

   (*) Stored in NSString
*/

@class MulleCppReuseCharactersToken;
@class MulleCppReuseGenericToken;
@class MulleCppReuseMultilineCommentToken;
@class MulleCppReuseIdentifierToken;
@class MulleCppReuseIntegerToken;
@class MulleCppReuseNumberToken;
@class MulleCppReuseStringToken;
@class MulleCppReuseGenericLexerToken;

// dual use/reuse
@class MulleCppSingleSpaceToken;
@class MulleCppSingleNewlineToken;


//
// opcodes, not produced by the lexer
// 0 is the user as CPP, we have 255 possible code values
//
enum MulleCppOpcode
{
   pragma = LEXER_USER_OPCODE( 0, 0),  // #pragma something
   line   = LEXER_USER_OPCODE( 0, 1),  // #line nr
   file   = LEXER_USER_OPCODE( 0, 2)   // #line nr "file"
};

// format for reusable token
struct MulleCppReuseTokens
{
   MulleCppReuseCharactersToken         *characters;
   MulleCppReuseGenericToken            *generic; // extra special
   MulleCppReuseIdentifierToken         *identifier;
   MulleCppReuseMultilineCommentToken   *multiline_comment;
   MulleCppReuseIntegerToken            *integer;
   MulleCppReuseNumberToken             *number;
   MulleCppReuseStringToken             *string;
   MulleCppReuseGenericLexerToken       *lexer;
   // singletons really
   MulleCppSingleSpaceToken             *single_space;
   MulleCppSingleNewlineToken           *newline;
};

@class MulleCppStringToken;

typedef uint32_t     MulleTokenCode;  // important that this stays 32 bit for keyword table in parser
typedef NSUInteger   MulleTokenType;

//
// Because of continuation almost any token can contain newlines. But those
// which have not, which is the vast majority, can be represented more efficiently.
// So MulleCppToken splits off into -> MulleMultiLineToken for storing
// ranges. Then there is MulleCppStringToken : MulleCppToken for most
// strings and MulleCppMultiLineStringToken : MulleMultiLineToken for strings
// with embedded newlines for example. This creates quite a bit of classes.
// But it should be worth it in the end.
//
@interface MulleCppToken : NSObject < NSCopying, MulleObjCClassCluster>

// TODO: move to subclasses
@property( copy) id   object;

+ (instancetype) reusableTokenWithLexer:(struct lexer *) l
                            reuseTokens:(struct MulleCppReuseTokens *) reuse
                        allowLexerToken:(BOOL) allowLexerToken;

+ (instancetype) newWithLexer:(struct lexer *) l;
+ (instancetype) newWithObject:(id) obj;
+ (instancetype) newWithLexerToken:(struct lexer_token *) t;
// useful for testing
+ (instancetype) newWithTokenCode:(MulleTokenCode) code;


- (NSUInteger) numberOfNewlines;
- (MulleTokenType) tokenType;
- (MulleTokenCode) tokenCode;

- (BOOL) isSpace;
- (BOOL) isSameLine; // is not a newline or an EOF (if exists)
- (BOOL) isNewline;  // multiline comments don't count !
- (BOOL) isIdentifier;
- (BOOL) isNumber;
- (BOOL) isString;
- (BOOL) isCharacters;

//
// This outputs the preprocessed output, possibly containing
// # <int> <file> line information. I.e. all directives and
// continuation are removed from the output
//
- (NSUInteger) fputs:(FILE *) fp;

- (MulleCppStringToken *) stringize;
- (NSString *) stringizeDescription;

@end


//
// The String token, just keeps the string in "object", which will
// be an MulleASCIIRangesString (usually, if not manually set) so
// we can get the ranges back that way, if we need, so we don't need
// a multiline storage. Otherwise place it into MulleCppGenericStorage.
//
// manually created string tokens should have newlines set to 0
// as they don't reflect lexed source and would trip up line counting ?
//
@interface MulleCppStringToken : MulleCppToken
@end


@interface MulleCppIdentifierToken : MulleCppToken

- (BOOL) isStrictlyConforming;

@end


@interface MulleCppLexerRangesToken : MulleCppToken
{
   struct lexer_rangearray   _ranges;
}

+ (instancetype) newWithLexerRangesToCopy:(struct lexer_rangearray *) array
                                   object:(id) object;
+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) t
                             object:(id) object;

+ (instancetype) tokenByCombiningLexerRangesToken:(MulleCppLexerRangesToken *) left
                             withLexerRangesToken:(MulleCppLexerRangesToken *) right;
+ (instancetype) tokenByCombiningLexerRangesToken:(MulleCppLexerRangesToken *) left
                              withIdentifierToken:(MulleCppIdentifierToken *) right;

@end


//
// TODO: reevaluate if numberOfNewlines is ever used in real life
//       and if not, simplify the lexer
//
@interface MulleCppMultilineCommentToken : MulleCppLexerRangesToken
{
   NSUInteger   _numberOfExtraNewlines;  //
}

+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) range
              numberOfExtraNewlines:(NSUInteger) lines;

- (NSUInteger) numberOfExtraNewlines;

@end


@interface MulleCppGenericToken : MulleCppLexerRangesToken
{
   lexer_code_t  _code;
}

+ (instancetype) newWithLexerRanges:(struct lexer_rangearray *) range
                               code:(lexer_code_t) code;

+ (instancetype) newWithOpcode:(lexer_code_t) code;
+ (instancetype) newWithObject:(id) object
                          code:(lexer_code_t) code;

@end


//
// Numbers are kept as-is. The Object method may fail though, if the number
// text can not be converted as a whole into an integer or a fp
//
@interface MulleCppNumberToken : MulleCppLexerRangesToken
@end


@interface MulleCppIntegerToken : MulleCppNumberToken
@end


@interface MulleCppCharactersToken : MulleCppNumberToken
@end



//
// same as superclasses, but these ensure, that you can only copy the token
// and not retain it (at least in -O0)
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

@interface MulleCppReuseMultilineCommentToken : MulleCppMultilineCommentToken <MulleCppReuseableToken>
@end

/*
@interface MulleCppReuseSimpleToken     : MulleCppSimpleToken <MulleCppReuseableToken>
@end
@interface MulleCppReuseSingleSpaceToken : MulleCppSingleSpaceToken <MulleCppReuseableToken>
@end
@interface MulleCppReuseNewlineToken     : MulleCppSingleNewlineToken <MulleCppReuseableToken>
@end
*/

//
// the generic reference reuse token is extra special, as it is just a wrapper
// around the lexer, its state will change when the next token is lexed,
// the next lexed token may not be a generic token at all so
//
@interface MulleCppReuseGenericLexerToken : MulleCppToken <MulleCppReuseableToken>
{
   struct lexer   *_lexer;
}
@end



//
// This represents a single whitespace. It's assumed that
// it appears often enough to be useful. Multiple spaces
// are handled by MulleCppGenericToken. As its always the
// same, we keep it around as a singleton.
//
@interface MulleCppSingleSpaceToken : MulleCppToken < MulleObjCSingleton>
@end


//
// This represents a single newline. It's assumed that
// it appears often enough to be useful. Multiple newlines
// are handled by MulleCppGenericToken. As its always the
// same, we keep it around as a singleton.
//
@interface MulleCppSingleNewlineToken : MulleCppToken < MulleObjCSingleton>

- (NSUInteger) numberOfNewlines;

@end

//
// With the simple tokens '*' or '<<' for example, we expect
// the most gains, as we can in the single line version just
// store an opcodea as there are no continuations
// Otherwise use a MulleCppGenericToken. As they are always
// the same for a small number of fixed opcodes we keep them
// around as a singleton.
//
@interface MulleCppSimpleToken : MulleCppToken
{
   lexer_code_t  _code;
}

+ (instancetype) newWithOpcode:(lexer_code_t) code;

@end



static inline void   _MulleCppReuseTokensInit( struct MulleCppReuseTokens *p)
{
   p->characters        = [MulleCppReuseCharactersToken new];
   p->generic           = [MulleCppReuseGenericToken new];
   p->identifier        = [MulleCppReuseIdentifierToken new];
   p->multiline_comment = [MulleCppReuseMultilineCommentToken new];
   p->integer           = [MulleCppReuseIntegerToken new];
   p->number            = [MulleCppReuseNumberToken new];
   p->string            = [MulleCppReuseStringToken new];
   p->lexer             = [MulleCppReuseGenericLexerToken new];
   // not MulleCppReuseableToken, these can be retained need not be copied
   p->newline           = [MulleCppSingleNewlineToken new];
   p->single_space      = [MulleCppSingleSpaceToken new];
}


static inline void   MulleCppReuseTokensDone( struct MulleCppReuseTokens *p)
{
   if( p)
   {
     [p->single_space release];
     [p->newline release];
     [p->lexer release];
     [p->string release];
     [p->multiline_comment release];
     [p->number release];
     [p->integer release];
     [p->identifier release];
     [p->generic release];
     [p->characters release];
   }
}


