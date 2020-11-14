//
//  MulleCppTranslationUnit.m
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

#import "MulleCppToken.h"


@class MulleCpp;
@class MulleCppIf;
@class MulleCppMacro;


enum MulleCppWrapperInclusionState
{
  MulleCppWrapperInclusionPoisoned   = -1,
  MulleCppWrapperInclusionUnknown    = 0x0,  // -> WrapperInclusionIfndefSeen, WrapperInclusionPoisoned
  MulleCppWrapperInclusionIfndefSeen = 0x1,  // -> WrapperInclusionDefineSeen, WrapperInclusionPoisoned
  MulleCppWrapperInclusionDefineSeen = 0x3,  // -> WrapperInclusionEndifSeen, WrapperInclusionPoisoned
  MulleCppWrapperInclusionEndifSeen  = 0x4,  // WrapperInclusionEndifSeen
};


//
// Each translation unit has its own lexer. An include file is a translation
// unit as is the source file. Each translation unit has its own
// #if/#else/#endif stack.
//
// You can also, if so desired use a C string, instead of a file to feed the
// translation unit its source As the translation unit is an enumerator, you
// retrieve tokens with -nextObject.
//
@interface MulleCppTranslationUnit : NSEnumerator
{
   struct lexer                     _lexer;
#if 0
   IMP                              _actionIMP;
#endif
   NSUInteger                       _ignoring;      // #if or #else path
   NSMutableArray                   *_ifStack;      // we remember the #if #else tokens here
   struct MulleCppReuseTokens       _reuseTokens;

   // these are tokens provided by macros, they are consumed by nextObject
   // until empty, then tokens are fetched from the lexer again
   NSEnumerator                    *_tokenRover; // we remember the #if #else tokens here
   MulleCppToken                   *_currentExpressionToken;     // crude lookahed storage (ephemeral)

// sorta @private
   enum MulleCppWrapperInclusionState   _wrapperInclusionState;

   // some storage to keep track of linenumbers for error display
   NSUInteger                           _directiveLine;
   NSUInteger                           _includeLine;
}

@property( assign) MulleCpp   *cpp;
// a separate callback mechanism when not using the NSEnumerator interfac
#if 0
@property( assign) id         target;
@property( assign) SEL        action;
#endif
@property( assign) BOOL       debugLexer;
@property( assign) BOOL       tokenizesWhitespaceAndComments;

// the #ifndef #define #endif key (set by tokenizer)
@property( readonly, copy) NSString   *wrapperInclusionKey;

// its here coz reasons...
@property( copy)   NSString    *filename;

@property( assign, getter=isSystemHeader) BOOL        systemHeader;  // where the tokenfile will be saved to/read from
@property( assign, getter=isObjectiveC) BOOL          objectiveC;    // set, if a file has been imported in "objc" mode
@property( assign, getter=isPassingDirectives) BOOL   passesDirectives; // set, if a file has been imported in "objc" mode

- (instancetype) initWithData:(NSData *) data;
- (instancetype) initWithUTF8Data:(struct mulle_utf8data) data;
- (instancetype) initWithString:(NSString *) s;
- (instancetype) initWithCString:(char *) s;

// the contents of MulleCppToken may be clobbered by a subsequent call to
// nextRetainedToken, so to keep it around you need to copy it!
- (MulleCppToken *) nextObject;
- (void) lexerLoop;

- (void) pushIf:(MulleCppIf *) token;
- (void) pushRetainedIf:(MulleCppIf *) token;
- (MulleCppIf *) peekIf;
- (MulleCppIf *) popIf;
- (void) checkIfStack;

- (NSEnumerator *) enumerateTokensInArray:(NSArray *) tokens;
- (NSEnumerator *) enumerateTokensOfMacro:(MulleCppMacro *) macro;

- (NSInteger) line;

- (void) fputs:(FILE *) fp;

- (NSData *) data;  // full source of translation unit

- (NSDictionary *) lexerInfo;
- (NSArray *) stacktraceInfos;

@end

// keys of lexerInfo
extern NSString  *MulleCppLineKey;     // = @"line";
extern NSString  *MulleCppFilenameKey; // = @"filename";
extern NSString  *MulleCppSourceKey;   // = @"source";
extern NSString  *MulleCppColumnKey;   //  = @"column";


// #if 0
// #else         state  = MulleCppIfNoticing
// #endif

// #if 1         state  = MulleCppIfNoticing
// #else         state  = MulleCppIfIgnoring
// #endif

// #if 0
// #elif 1       state  = MulleCppIfNoticing
// #elif egal    state  = MulleCppIfIgnoring
// #else
// #endif
enum MulleCppIfState
{
   MulleCppIfSleeping = 0,
   MulleCppIfNoticing = 1,
   MulleCppIfIgnoring = 2
};

// we push this on the ifStack
@interface MulleCppIf : NSObject
{
   NSUInteger   _line;
}

+ (instancetype) newWithLine:(NSUInteger) line;

@property (assign) enum MulleCppIfState   state;

- (NSUInteger) line;


@end

