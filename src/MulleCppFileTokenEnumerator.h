//
//  MulleCppFile.m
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
# if __has_include( "MulleCppTokenEnumerator.h")
#  import "MulleCppTokenEnumerator.h"
# endif
#endif

#import "import.h"

#import "MulleCppToken.h"
#import "MulleCppFile.h"


@class MulleCpp;
@class MulleCppIf;
@class MulleCppMacro;

//
// Each translation unit has its own lexer. An include file is a translation
// unit as is the source file. Each translation unit has its own
// #if/#else/#endif stack.
//
// You can also, if so desired use a C string, instead of a file to feed the
// translation unit its source As the translation unit is an enumerator, you
// retrieve tokens with -nextObject.
//
@interface MulleCppFileTokenEnumerator : MulleCppInferiorTokenEnumerator
{
   struct lexer     _lexer;
   NSUInteger       _ignoring;      // #if or #else path
   NSMutableArray   *_ifStack;      // we remember the #if #else tokens here
   MulleCppFile     *_file;

// sorta @private
   // some storage to keep track of linenumbers for error display
   NSUInteger       _directiveLine;
   NSUInteger       _includeLine;

   BOOL                                 _handlesDirectives;
   enum MulleCppWrapperInclusionState   _wrapperInclusionState;
}

@property( readonly, retain) MulleCppFile   *file;

+ (instancetype) newWithFile:(MulleCppFile *) file;

- (void) pushIf:(MulleCppIf *) token;
- (void) pushRetainedIf:(MulleCppIf *) token;
- (MulleCppIf *) peekIf;
- (MulleCppIf *) popIf;
- (void) checkIfStack;

- (NSUInteger) lastDirectiveLine;
- (NSUInteger) line;

- (void) invalidate;

@end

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

