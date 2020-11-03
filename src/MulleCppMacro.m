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
#import "MulleCppMacro.h"

#import "import-private.h"

#import "MulleCpp.h"
#import "MulleCpp+File.h"
#import "MulleCppToken.h"
#import "MulleCppTokenEnumerator.h"
#import "MulleCppTranslationUnit.h"


#ifdef DEBUG
# define TRACE_MACRO
#endif


@implementation MulleCppMacro

static struct
{
   NSArray   *integerZeroTokens;
   NSArray   *integerOneTokens;
} Self;


static NSArray  *integerOneTokens( void)
{
   MulleCppIntegerToken   *token;

   if( ! Self.integerOneTokens)
   {
      token                 = [MulleCppIntegerToken newWithObject:@1];
      Self.integerOneTokens = [[NSArray alloc] mulleInitWithRetainedObjects:&token
                                                                      count:1];
   }
   return( Self.integerOneTokens);
}

static NSArray  *integerZeroTokens( void)
{
   MulleCppIntegerToken   *token;

   if( ! Self.integerZeroTokens)
   {
      token                 = [MulleCppIntegerToken newWithObject:@0];
      Self.integerZeroTokens = [[NSArray alloc] mulleInitWithRetainedObjects:&token
                                                                      count:1];
   }
   return( Self.integerZeroTokens);
}


+ (void) deinitialize
{
   [Self.integerZeroTokens release];
   [Self.integerOneTokens release];
}

- (instancetype) init
{
   _tokens = [NSMutableArray new];
   return( self);
}


- (BOOL) isFunctionMacro
{
   return( _parameters != nil);
}


- (void) setFunctionMacro:(BOOL) flag
{
   if( flag)
      _parameters = [NSMutableArray new];
   else
   {
      [_parameters autorelease];
      _parameters = nil;
   }
}


- (BOOL) isObjectMacro
{
   return( _parameters == nil);
}


- (BOOL) isLineMacro
{
   return( NO);
}


- (BOOL) isFileMacro
{
   return( NO);
}


- (BOOL) isSpecialCppMacro
{
   return( NO);
}


- (void) addToParameters:(NSString *) s
{
   NSParameterAssert( [s isKindOfClass:[NSString class]]);
   NSParameterAssert( _parameters);

   [_parameters addObject:s];
}


- (void) addToTokens:(MulleCppToken *) token
{
   NSParameterAssert( [token isKindOfClass:[MulleCppToken class]]);

   [_tokens addObject:token];
}


- (void) dealloc
{
   [_parameters release];
   [_tokens release];

   [super dealloc];  // call at end
}


- (NSArray *) parameters
{
   return( _parameters);
}


- (NSArray *) tokens
{
   return( _tokens);
}


- (NSString *) description
{
   return( [[self tokens] description]);
}


- (NSString *) mulleQuotedDescriptionIfNeeded
{
   return( [[self tokens] mulleQuotedDescriptionIfNeeded]);
}

// conveniences
+ (instancetype) newMacroWithName:(NSString *) name
                     integerValue:(NSInteger) value
{
   MulleCppMacro          *macro;
   MulleCppIntegerToken   *token;
   NSArray                *tokens;

   switch( value)
   {
   case 1 :
      tokens = integerOneTokens();
      break;

   case 0 :
      tokens = integerZeroTokens();
      break;

   default :
      token  = [[MulleCppIntegerToken newWithObject:@(value)] autorelease];
      tokens = @[ token ];
   }

   macro = [self new];
   [macro setName:name];
   [macro setTokens:tokens];
   return( macro);
}


+ (instancetype) newMacroWithName:(NSString *) name
                      stringValue:(NSString *) value
{
   MulleCppMacro         *macro;
   MulleCppStringToken   *token;
   NSArray               *tokens;

   token  = [[MulleCppStringToken newWithObject:value] autorelease];
   tokens = @[ token ];

   macro = [self new];
   [macro setName:name];
   [macro setTokens:tokens];
   return( macro);
}

@end


@implementation MulleCppMacro( NSEnumerator)

- (NSArray *) expandedTokensWithArguments:(NSArray *) arguments
{
   MulleCppToken    *token;
   NSMutableArray   *expandedTokens;
   NSArray          *argumentTokens;
   NSUInteger       i;
   NSUInteger       n;
   NSUInteger       m;
   NSString         *parameter;
   id               key;

#ifdef TRACE_MACRO
   NSLog( @"MACRO expand  %@ : %@", _name, arguments);
#endif

   n = [_parameters count];
   m = [arguments count];
   if( ! n)
   {
      if( ! m)
         return( self->_tokens);

      // empty argument is acceptable, if only one parameter
      if( m == 1 && [[arguments lastObject] count] == 0)
         return( self->_tokens);
   }

   if( m < n)
      [NSException raise:NSGenericException
                  format:@"too few arguments"];
   if( m > n && ! _variadic)
      [NSException raise:NSGenericException
                  format:@"too many arguments"];

   //
   // convert token stream..
   //
   expandedTokens = [NSMutableArray array];
   for( token in self->_tokens)
   {
      if( ! [token isIdentifier])
      {
         [expandedTokens addObject:token];
         continue;
      }

      key = [token object];
      for( i = 0; i < n; i++)
      {
         parameter = [_parameters objectAtIndex:i];
         if( [key isEqualToString:parameter])
         {
            argumentTokens = [arguments objectAtIndex:i];
            [expandedTokens addObjectsFromArray:argumentTokens];
            goto next;
         }
      }

      if( _variadic && [key isEqualToString:@"__VA__ARGS__"])
      {
         for( i = n; i < m; i++)
         {
            argumentTokens = [arguments objectAtIndex:i];
            [expandedTokens addObjectsFromArray:argumentTokens];
         }
      }
      else
         [expandedTokens addObject:token];
 next:
      ;
   }
   return( expandedTokens);
}


- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
                                arguments:(NSArray *) arguments
{
   MulleCppTokenEnumerator   *rover;
   NSArray                        *expandedTokens;

   rover = [[MulleCppTokenEnumerator new] autorelease];
   [rover setCpp:cpp];
   [rover setName:_name];

   expandedTokens = [self expandedTokensWithArguments:arguments];
   [rover pushEnumerator:[expandedTokens objectEnumerator]];

   return( rover);
}

@end


@implementation MulleCppFileLineMacro : MulleCppMacro

- (BOOL) isFileMacro
{
   return( ! _lineMacro);
}


- (NSString *) name
{
   return( _lineMacro ? @"__LINE__" : @"__FILE__");
}


- (NSArray *) tokens
{
   MulleCppTranslationUnit   *tu;
   NSString                  *filename;
   NSNumber                  *nr;
   NSUInteger                line;
   MulleCppToken             *token;

   // can be empty, when used during debugging for example
   tu = [_cpp currentTranslationUnit];
   if( _lineMacro)
   {
      line  = [tu line];
      nr    = [NSNumber numberWithUnsignedInteger:line];
      token = [[MulleCppIntegerToken newWithObject:nr] autorelease];
   }
   else
   {
      filename = [tu filename];
      filename = filename ? filename : @"<empty>";
      token    = [[MulleCppStringToken newWithObject:filename] autorelease];
   }
   return( @[ token]);
}

@end



@implementation MulleCppQueryMacro : MulleCppMacro

- (BOOL) queryCpp:(MulleCpp *) cpp
       identifier:(NSString *) identifier
{
   return( NO);
}


- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
                                arguments:(NSArray *) arguments
{
   MulleCppToken   *token;
   MulleCppMacro   *macro;
   NSArray         *tokens;
   NSArray         *argumentTokens;
   NSString        *identifier;

   if( [arguments count] != 1)
      [NSException raise:NSGenericException
                  format:@"%@ requires one argument", [self name]];

   argumentTokens = [arguments objectAtIndex:0];
   if( [argumentTokens count] != 1)
      [NSException raise:NSGenericException
                  format:@"%@ requires one argument", [self name]];
   token = [argumentTokens objectAtIndex:0];
   NSParameterAssert( [token isKindOfClass:[MulleCppToken class]]);
   if( ! [token isIdentifier])
      [NSException raise:NSGenericException
                  format:@"%@ requires an identifier as argument", [self name]];

   identifier = [token object];
   if( [self queryCpp:cpp
           identifier:identifier])
      tokens = integerOneTokens();
   else
      tokens = integerZeroTokens();

   return( [tokens objectEnumerator]);
}

@end


@implementation MulleCppDefinedMacro

- (BOOL) isSpecialCppMacro
{
   return( YES);
}


- (BOOL) queryCpp:(MulleCpp *) cpp
       identifier:(NSString *) identifier
{
   MulleCppMacro   *macro;

   macro  = [cpp macroForKey:identifier];
   return( macro != nil);
}

@end


@implementation MulleCppHasAttributeMacro : MulleCppQueryMacro

- (BOOL) queryCpp:(MulleCpp *) cpp
       identifier:(NSString *) identifier
{
   NSString   *s;

   s  = [[cpp attributes] member:identifier];
   return( s != nil);
}

@end


@implementation MulleCppHasBuiltInMacro : MulleCppQueryMacro

- (BOOL) queryCpp:(MulleCpp *) cpp
       identifier:(NSString *) identifier
{
   NSString   *s;

   s  = [[cpp builtins] member:identifier];
   return( s != nil);
}

@end


@implementation MulleCppHasExtensionMacro

- (BOOL) queryCpp:(MulleCpp *) cpp
       identifier:(NSString *) identifier
{
   NSString   *s;

   s  = [[cpp extensions] member:identifier];
   return( s != nil);
}

@end


@implementation MulleCppHasFeatureMacro

- (BOOL) queryCpp:(MulleCpp *) cpp
       identifier:(NSString *) identifier
{
   NSString   *s;

   s  = [[cpp features] member:identifier];
   return( s != nil);
}

@end


@implementation MulleCppHasIncludeMacro

//
// this needs to actually search for the file, trouble is we need
// a string or lozenge_string here, but how do we get a lozenge string
// post facto ? We don't! Therefore we need to recombine the tokens of
// a lozenge string into a new one
//
- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
                                arguments:(NSArray *) arguments
{
   MulleCppToken   *token;
   MulleCppMacro   *macro;
   NSArray         *tokens;
   NSArray         *argumentTokens;
   NSString        *filename;
   BOOL            exists;

   if( [arguments count] != 1)
      [NSException raise:NSGenericException
                  format:@"%@ requires one argument", [self name]];

   argumentTokens = [arguments objectAtIndex:0];
   if( [argumentTokens count] < 1)
      [NSException raise:NSGenericException
                  format:@"%@ requires an argument", [self name]];
   token = [argumentTokens objectAtIndex:0];
   NSParameterAssert( [token isKindOfClass:[MulleCppToken class]]);

   // TODO: treat lozenge szring
   exists = NO;
   if( [token isString])
   {
      if( [argumentTokens count] != 1)
         [NSException raise:NSGenericException
                     format:@"%@ requires one argument", [self name]];
      filename = [token object];
      if( [cpp pathOfQuoteFileNamed:filename
                     isSystemHeader:NULL])
         exists = YES;
   }
   else
   {
      [NSException raise:NSGenericException
                  format:@"%@ requires a string as argument", [self name]];
      if( [cpp pathOfLozengeFileNamed:filename
                       isSystemHeader:NULL])
         exists = YES;
   }

   if( exists)
      tokens = integerOneTokens();
   else
      tokens = integerZeroTokens();

   return( [tokens objectEnumerator]);
}

@end
