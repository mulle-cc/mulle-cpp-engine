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
@class MulleCppFile;


//
// A MulleCppMacro is the storage for a multitoken #define <identifier> or
// a single- or multitoken #define <identifier> '(' ... ')'
//
// A single-token define is stored with it's token only.
//
// As tokens are all defined on the same line (with possible continuations)
// the tokens themselves when stored can not contain newlines. This is
// important for line counts.
//
// Retrieve the macro tokens with tokenEnumeratorWithCpp:arguments: which
// returns a MulleCppMacroTokenEnumerator.
//
@interface MulleCppMacro : NSObject
{
   NSMutableArray   *_parameters;
}

@property( copy)              NSString       *name;
@property( copy)              NSString       *variadicName;
@property( getter=isVariadic) BOOL           variadic;
@property( retain)            NSArray        *tokens;
@property( assign)            MulleCppFile   *file;

// remembers where macro was defined
@property( copy)              NSString       *filename;
@property( copy)              NSString       *directory;
@property( assign)            NSUInteger     line;

- (void) addToParameters:(NSString *) s;
- (NSArray *) parameters;

// https://gcc.gnu.org/onlinedocs/cpp/Macros.html#Macros
- (BOOL) isFunctionMacro;
- (void) setFunctionMacro:(BOOL) flag;
- (BOOL) isObjectMacro;
- (BOOL) isFileMacro;
- (BOOL) isLineMacro;
- (BOOL) isSpecialCppMacro;   // mainly just "defined"

+ (instancetype) newMacroWithName:(NSString *) name
                     integerValue:(NSInteger) value;
+ (instancetype) newMacroWithName:(NSString *) name
                      stringValue:(NSString *) value;

- (void) makeLastParameterVariadic;

@end

@class MulleCpp;


@interface MulleCppMacro( MulleCppMacroTokenEnumerator)

- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
                                arguments:(NSArray *) arguments;
@end


//
// Two special macro classes, they retrieve the value via
// cpp (who knows the current translation unit) dynamically
//
@interface MulleCppFileLineMacro : MulleCppMacro

@property( assign, getter=isLineMacro) BOOL   lineMacro;   // otherwise is isFileMacro
@property( assign) MulleCpp   *cpp;

- (BOOL) isFileMacro;

@end


@interface MulleCppQueryMacro : MulleCppMacro

- (BOOL) queryCpp:(MulleCpp *) cpp
       identifier:(NSString *) identifier;
@end

/*
//
// for defined( x), probably also need some more for
// unfortunately defined can also be written like defined x ...
//
// though the compiler needs to set them somehow
//
@interface MulleCppDefinedMacro : MulleCppQueryMacro
@end
*/

//
// https://gcc.gnu.org/onlinedocs/cpp/Conditional-Syntax.html#Conditional-Syntax
//
// __has_attribute(x)   // set of strings
// __has_builtin(x)     // set of strings
// __has_extension(x)   // set of strings
// __has_feature(x)     // set of strings

// doing these as macros is compatible:
//
// int  main( int argc, char *argv[])
// {
//     printf( "%d\n", __has_attribute(x));
//     return( 0);
// }

@interface MulleCppHasAttributeMacro : MulleCppQueryMacro
@end
@interface MulleCppHasBuiltInMacro : MulleCppQueryMacro
@end
@interface MulleCppHasExtensionMacro : MulleCppQueryMacro
@end
@interface MulleCppHasFeatureMacro : MulleCppQueryMacro
@end

// __has_include(x)     // search functionality
@interface MulleCppHasIncludeMacro : MulleCppQueryMacro
@end
