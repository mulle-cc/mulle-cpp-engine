//
//  MulleCppMacro.m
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


@class MulleCppToken;


//
// A MulleCppMacro is the storage for a multitoken #define <identifier> or
// a single- or multitoken #define <identifier> '(' ... ')'
//
// A single-token define is stored with it's token only
//
@interface MulleCppMacro : NSObject
{
   NSMutableArray   *_parameters;
   NSMutableArray   *_tokens;
}

@property( copy)                 NSString         *name;
@property( getter=isVariadic)    BOOL             variadic;
@property( relationship, retain) NSMutableArray   *tokens;

- (void) addToParameters:(NSString *) s;
- (NSArray *) parameters;

// https://gcc.gnu.org/onlinedocs/cpp/Macros.html#Macros
- (BOOL) isFunctionMacro;
- (void) setFunctionMacro:(BOOL) flag;
- (BOOL) isObjectMacro;

@end

@class MulleCpp;


@interface MulleCppTokenEnumerator : NSEnumerator
{
   NSMutableArray  *_roverStack;
 @private
   NSEnumerator    *_rover;
   IMP             _IMP;
}

@property( retain) MulleCpp   *cpp;
@property( copy ) NSString    *name;  // used for self referential checks
@property( retain) NSArray    *arguments;

- (void) pushEnumerator:(NSEnumerator *) rover;
- (NSEnumerator *) popEnumerator;

@end


@interface MulleCppMacro( MulleCppTokenEnumerator)

- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
                                arguments:(NSArray *) arguments;
@end


@interface NSArray( MulleCppTokenEnumerator)

- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp;

@end
