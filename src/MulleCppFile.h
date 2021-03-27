//
//  MulleCppTokenFile.m
//  mulle-cpp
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
#import "import.h"


@class MulleCpp;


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
@interface MulleCppFile : NSObject
{
   NSData                              *_data;
   enum MulleCppWrapperInclusionState   _wrapperInclusionState;
}

@property( assign) MulleCpp            *cpp;

@property( copy) NSString              *path;
@property( copy) NSString              *filename;
@property( readonly, copy) NSString    *directory;

@property( assign, getter=isSystemHeader) BOOL   systemHeader;  // where the tokenfile will be saved to/read from
@property( assign, getter=isObjectiveC) BOOL     objectiveC;    // set, if a file has been imported in "objc" mode

// the #ifndef #define #endif key (set by tokenizer)
@property( copy) NSString              *wrapperInclusionKey;


// for tests only
+ (NSData *) dataOfFileAtAbsolutePath:(NSString *) path;

+ (instancetype) objectWithPath:(NSString *) path;
- (instancetype) initWithPath:(NSString *) path;
- (instancetype) initWithData:(NSData *) data
                         path:(NSString *) path;

- (instancetype) initWithData:(NSData *) data;
- (instancetype) initWithUTF8Data:(struct mulle_utf8data) data;
- (instancetype) initWithString:(NSString *) s;
- (instancetype) initWithCString:(char *) s;

- (NSEnumerator *) tokenEnumerator;
- (NSData *) data;  // full source of translation unit

- (void) setWrapperInclusionState:(enum MulleCppWrapperInclusionState) state;

+ (void) printStatisticsToFILE:(FILE *) fp;

@end
