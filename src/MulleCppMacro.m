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
#import "MulleCppMacroTokenEnumerator.h"
#import "MulleCppFileTokenEnumerator.h"
#import "MulleCppFile.h"
#import "NSException+MulleCpp.h"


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
   Self.integerZeroTokens = nil;
   [Self.integerOneTokens release];
   Self.integerOneTokens = nil;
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


- (void) dealloc
{
   [_parameters release];

   [super dealloc];  // call at end
}


- (NSArray *) parameters
{
   return( _parameters);
}


//
// turns foo... as last parameter into a variadic macro
//
- (void) makeLastParameterVariadic
{
   NSString   *name;

   NSParameterAssert( ! _variadic);

   name = [_parameters mulleRemoveLastObject];
   assert( name);
   [self setVariadicName:name];
   [self setVariadic:YES];
}


- (NSString *) variadicName
{
   return( _variadicName ? _variadicName : @"__VA_ARGS__");
}


- (void) setTokens:(NSArray *) tokens
{
   MulleCppToken   *token;

#ifdef DEBUG
   for( token in tokens)
      NSParameterAssert( ! [token conformsToProtocol:@protocol( MulleCppReuseableToken)]);
#endif

   token = [tokens mulleFirstObject];
   switch( [token tokenCode])
   {
   case lexer_eol_comment :
   case lexer_multiline_comment :
   case lexer_newline :
   case lexer_whitespace :
      [NSException raise:MulleCppSyntaxException
                  format:@"whitespace or comments cannot appear at either end of a macro expansion"];

   case lexer_hash_hash :
      [NSException raise:MulleCppSyntaxException
                  format:@"'##' cannot appear at either end of a macro expansion"];
   }

   token = [tokens lastObject];
   switch( [token tokenCode])
   {
   case lexer_eol_comment :
   case lexer_multiline_comment :
   case lexer_newline :
   case lexer_whitespace :
      [NSException raise:MulleCppSyntaxException
                  format:@"whitespace or comments cannot appear at either end of a macro expansion"];

   case lexer_hash_hash :
      [NSException raise:MulleCppSyntaxException
                  format:@"'##' cannot appear at either end of a macro expansion"];
   case lexer_hash : // might be superflous
      [NSException raise:MulleCppSyntaxException
                  format:@"'#' is not followed by a macro parameter"];
   }

   assert( ! tokens || ! _tokens); // either set or clear
   [_tokens autorelease];
   _tokens = [tokens retain];
}


- (NSString *) description
{
   NSArray   *tokens;

   tokens = [self tokens];
   if( ! tokens)
      tokens = [NSArray array];
   return( [tokens description]);
}


- (NSString *) mulleQuotedDescriptionIfNeeded
{
   NSArray   *tokens;

   tokens = [self tokens];
   if( ! tokens)
      tokens = [NSArray array];
   return( [tokens mulleQuotedDescriptionIfNeeded]);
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


static MulleCppToken  *MulleCppStringizeToken( MulleCppToken *token)
{
   if( ! token)
      return( [[MulleCppStringToken newWithObject:@""] autorelease]);
   return( [token stringize]);
}


static MulleCppToken  *MulleCppStringizeTokens( NSArray *tokens)
{
   NSMutableString   *s;
   MulleCppToken     *token;

   s = [NSMutableString string];
   for( token in tokens)
      [s appendString:[token stringizeDescription]];
   return( [[MulleCppStringToken newWithObject:s] autorelease]);
}


//
// https://gcc.gnu.org/onlinedocs/cpp/Concatenation.html
//
static MulleCppToken  *MulleCppConcatToken( MulleCppToken *left,
                                            MulleCppToken *right)
{
   NSString         *identifier;
   lexer_code_t   code;

   if( ! right || [right isSpace])
      return( left);

   switch( [left tokenType])
   {
   case MulleCppSimpleTokenType  :
      // you can concat '+' and '+' for example (yay)
      switch( [right tokenType])
      {
      case MulleCppSimpleTokenType      :
         // combine valid operators
         code = lexer_code_concat( [(MulleCppSimpleToken *) left tokenCode],
                                   [(MulleCppSimpleToken *) right tokenCode]);
         if( code)
            return( [[MulleCppSimpleToken newWithOpcode:code] autorelease]);
      }
      break;

   case MulleCppIdentifierTokenType  :
      // MulleCppIntegerTokenType -> MulleCppNumberTokenType
      // MulleCppIdentifierTokenType -> MulleCppIdentifierTokenType
      switch( [right tokenType])
      {
      case MulleCppIntegerTokenType     :
         identifier = [[left object] stringByAppendingString:[right description]];
         return( [[MulleCppIdentifierToken newWithObject:identifier] autorelease]);

      case MulleCppIdentifierTokenType  :
         identifier = [[left object] stringByAppendingString:[right object]];
         return( [[MulleCppIdentifierToken newWithObject:identifier] autorelease]);
      }
      break;

   case MulleCppNumberTokenType      :
      // MulleCppIntegerTokenType -> MulleCppNumberTokenType
      // MulleCppNumberTokenType -> MulleCppNumberTokenType
      // MulleCppIdentifierTokenType -> MulleCppNumberTokenType (?) what about $ ?
      switch( [right tokenType])
      {
      case MulleCppIdentifierTokenType  :
         if( ! [(MulleCppIdentifierToken *) right isStrictlyConforming])
            break;
         // identifier is not a lexer range (ay)
         return( [MulleCppNumberToken tokenByCombiningLexerRangesToken:(MulleCppNumberToken *) left
                                                   withIdentifierToken:(MulleCppIdentifierToken *) right]);
      case MulleCppNumberTokenType  :
      case MulleCppIntegerTokenType  :
         return( [MulleCppNumberToken tokenByCombiningLexerRangesToken:(MulleCppNumberToken *) left
                                                  withLexerRangesToken:(MulleCppLexerRangesToken *) right]);
      }
      break;

   case MulleCppIntegerTokenType     :
      // MulleCppIntegerTokenType -> MulleCppIntegerTokenType
      // MulleCppNumberTokenType -> MulleCppNumberTokenType
      // MulleCppIdentifierTokenType -> MulleCppNumberTokenType
      switch( [right tokenType])
      {
      case MulleCppIntegerTokenType  :
         return( [MulleCppIntegerToken tokenByCombiningLexerRangesToken:(MulleCppIntegerToken *) left
                                                   withLexerRangesToken:(MulleCppIntegerToken *) right]);
      case MulleCppNumberTokenType  :
         return( [MulleCppNumberToken tokenByCombiningLexerRangesToken:(MulleCppIntegerToken *) left
                                                  withLexerRangesToken:(MulleCppNumberToken *) right]);
      case MulleCppIdentifierTokenType  :
         return( [MulleCppNumberToken tokenByCombiningLexerRangesToken:(MulleCppIntegerToken *) left
                                                   withIdentifierToken:(MulleCppIdentifierToken *)right]);
      }
      break;

   case MulleCppGenericTokenType :
      if( [left isSpace])
         return( right);
      break;

   default  :
      break;

   case MulleCppSingleSpaceTokenType :
   case MulleCppSingleNewlineTokenType     :
      return( right);
   }

   [NSException raise:MulleCppSyntaxException
               format:@"pasting formed '%@%@', an invalid preprocessing token",
                                    left, right];
   return( nil);
}


static void   MulleCppConcatTokensWithTokens( NSMutableArray *leftTokens,
                                              NSArray *rightTokens)
{
   MulleCppToken   *left;
   MulleCppToken   *right;
   MulleCppToken   *token;
   BOOL            first;

   do
      left  = [leftTokens mulleRemoveLastObject];
   while( [left isSpace]);

   // in theory left could be nil, can it be in practicality though ?
   right = [rightTokens mulleFirstObject];
   if( left)
      token = MulleCppConcatToken( left, right);
   else
      token = right;

   [leftTokens addObject:token];

   first = YES;
   for( token in rightTokens)
   {
      if( first)
      {
         first = NO;
         continue;
      }
      [leftTokens addObject:token];
   }
}


static void   MulleCppConcatTokensWithToken( NSMutableArray *leftTokens,
                                             MulleCppToken *right)
{
   MulleCppToken   *left;
   MulleCppToken   *token;

   left  = [leftTokens mulleRemoveLastObject];

   token = MulleCppConcatToken( left, right);
   [leftTokens addObject:token];
}


@implementation MulleCppMacro( NSEnumerator)

enum MulleCppMacroExpandMode
{
   MulleCppMacroExpandNormal,
   MulleCppMacroExpandStringize = lexer_hash,
   MulleCppMacroExpandConcat    = lexer_hash_hash
};


// if nil, token was not expanded
static NSArray   *MulleCppMacroTokenExpansion( MulleCppMacro *self,
                                               MulleCppToken *token,
                                               NSArray *arguments,
                                               NSString *va_args_name,
                                               NSUInteger m,
                                               NSUInteger n)
{
   MulleCppToken    *commaToken;
   NSArray          *argumentTokens;
   NSMutableArray   *expanded;
   NSString         *key;
   NSString         *parameter;
   NSUInteger       i;

   key = [token object];
   i   = 0;
   for( parameter in self->_parameters)
   {
      if( [key isEqualToString:parameter])
      {
         argumentTokens = [arguments objectAtIndex:i];
         return( argumentTokens);;
      }
      ++i;
   }

   if( self->_variadic && [key isEqualToString:va_args_name])
   {
      expanded = [NSMutableArray array];
      for( i = n; i < m; i++)
      {
         if( i > n)
         {
            // add a comma token here (sic)
            // may want to reuse commaToken ??
            commaToken = [MulleCppSimpleToken newWithOpcode:lexer_comma];
            [expanded mulleAddRetainedObject:commaToken];
         }
         [expanded addObjectsFromArray:[arguments objectAtIndex:i]];
      }
      return( expanded);
   }
   return( nil);
}


- (NSArray *) expandedTokensWithArguments:(NSArray *) arguments
{
   enum MulleCppMacroExpandMode   mode;
   id                             key;
   MulleCppToken                  *prevToken;
   MulleCppToken                  *token;
   NSArray                        *expansion;
   NSArray                        *tokens;
   NSMutableArray                 *expandedTokens;
   NSString                       *parameter;
   NSString                       *va_args_name;
   NSUInteger                     m;
   NSUInteger                     n;

#ifdef TRACE_MACRO
   NSLog( @"MACRO expand  %@ : %@", [self name], arguments);
#endif

   tokens       = [self tokens];    // unlazy
   va_args_name = [self variadicName];

   n = [_parameters count];
   m = [arguments count];
   if( ! n && ! self->_variadic)
   {
      if( ! m)
         return( tokens);

      // empty argument is acceptable, if only one parameter
      if( m == 1 && [[arguments lastObject] count] == 0)
         return( tokens);
   }

   if( m < n)
      [NSException raise:MulleCppSyntaxException
                  format:@"too few arguments for macro \"%@\"", _name];
   if( m > n && ! _variadic)
      [NSException raise:MulleCppSyntaxException
                  format:@"too many arguments for macro \"%@\"", _name];

   //
   // convert token stream..
   //
   mode           = MulleCppMacroExpandNormal;
   expandedTokens = nil;
   for( token in tokens)
   {
      switch( mode)
      {
      case MulleCppMacroExpandNormal :
         if( ! [token isIdentifier])
         {
            // check for '#' and '##'
            switch( [token tokenCode])
            {
            case lexer_hash     :
               mode = MulleCppMacroExpandStringize;
               continue;

            case lexer_hash_hash :
               mode = MulleCppMacroExpandConcat;
               continue;

            default :
               if( ! expandedTokens)
                  expandedTokens = [NSMutableArray array];
               [expandedTokens addObject:token];
               continue;
            }
         }
         break;

      case MulleCppMacroExpandStringize :
         if( [token isSpace])
            continue;

         mode = MulleCppMacroExpandNormal;
         // #define Y  3
         // #define stringize( b)	# b
         // printf( "%s\n", stringize( Y)); -> "Y\n"  not "3\n"
         expansion = MulleCppMacroTokenExpansion( self, token, arguments, va_args_name, m, n);
         if( expansion)
            token = MulleCppStringizeTokens( expansion);
         else
            token = MulleCppStringizeToken( token);
         expansion = nil;
         break;

      case MulleCppMacroExpandConcat :
         if( [token isSpace])
            continue;

         mode = MulleCppMacroExpandNormal;

         // do the crazy , ## __VA_LIST__ collapse where token isn't expanded
         // when __VA_LIST__ is empty. Conversely though we , ## __VA_LIST__
         // should not concat with ',' if __VA_LIST__ is filled
         //
         if( _variadic && [[token object] isEqual:va_args_name])
         {
            prevToken = [expandedTokens lastObject];
            if( [prevToken tokenCode] == lexer_comma)
            {
               if( m == n)
               {
                  [expandedTokens removeLastObject];
                  continue;
               }
               break;  // __VA_LIST__ is set, just append normally
            }
         }

         expansion = MulleCppMacroTokenExpansion( self, token, arguments, va_args_name, m, n);
         if( expansion)
            MulleCppConcatTokensWithTokens( expandedTokens, expansion);
         else
            MulleCppConcatTokensWithToken( expandedTokens, token);
         continue;
      }

      expansion = MulleCppMacroTokenExpansion( self, token, arguments, va_args_name, m, n);
      // TODO: make it a ctxt struct
      if( ! expandedTokens)
         expandedTokens = [NSMutableArray array];
      if( expansion)
         [expandedTokens addObjectsFromArray:expansion];
      else
         [expandedTokens addObject:token];
   }
   return( expandedTokens);
}


- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
                                arguments:(NSArray *) arguments
{
   MulleCppMacroTokenEnumerator   *rover;
   NSArray                        *tokens;

   tokens = [self expandedTokensWithArguments:arguments];
   if( ! tokens)
      return( nil);

   rover = [[MulleCppMacroTokenEnumerator newWithExpandedTokens:tokens] autorelease];
   [rover setCpp:cpp];
   [rover setMacro:self];
   [rover setName:[self name]];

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
   MulleCppFileTokenEnumerator   *rover;
   NSString                    *filename;
   NSNumber                    *nr;
   NSUInteger                  line;
   MulleCppToken               *token;

   assert( _cpp);

   // tu can be empty, when used during debugging for example
   rover = [_cpp currentFileTokenEnumerator];
   if( _lineMacro)
   {
      line  = [rover line];
      nr    = [NSNumber numberWithUnsignedInteger:line];
      token = [[MulleCppIntegerToken newWithObject:nr] autorelease];
   }
   else
   {
      filename = [[rover file] filename];
      filename = filename ? filename : @"<empty>";
      token    = [[MulleCppStringToken newWithObject:filename] autorelease];
   }
   return( @[ token]);
}


- (NSUInteger) line
{
   return( 1);
}


- (NSString *) filename
{
   return( @"<builtin>");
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
      [NSException raise:MulleCppSyntaxException
                  format:@"%@ requires one argument", [self name]];

   argumentTokens = [arguments objectAtIndex:0];
   if( [argumentTokens count] != 1)
      [NSException raise:MulleCppSyntaxException
                  format:@"%@ requires one argument", [self name]];
   token = [argumentTokens objectAtIndex:0];
   NSParameterAssert( [token isKindOfClass:[MulleCppToken class]]);
   if( ! [token isIdentifier])
      [NSException raise:MulleCppSyntaxException
                  format:@"%@ requires an identifier as argument", [self name]];

   identifier = [token object];
   if( [self queryCpp:cpp
           identifier:identifier])
      tokens = integerOneTokens();
   else
      tokens = integerZeroTokens();

   return( [tokens objectEnumerator]);
}


- (NSUInteger) line
{
   return( 1);
}


- (NSString *) filename
{
   return( @"<builtin>");
}

@end


/*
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
*/


@implementation MulleCppHasAttributeMacro

- (BOOL) queryCpp:(MulleCpp *) cpp
       identifier:(NSString *) identifier
{
   NSString   *s;

   s  = [[cpp attributes] member:identifier];
   return( s != nil);
}

@end


@implementation MulleCppHasBuiltInMacro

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
      [NSException raise:MulleCppSyntaxException
                  format:@"%@ requires one argument", [self name]];

   argumentTokens = [arguments objectAtIndex:0];
   if( [argumentTokens count] < 1)
      [NSException raise:MulleCppSyntaxException
                  format:@"%@ requires an argument", [self name]];
   token = [argumentTokens objectAtIndex:0];
   NSParameterAssert( [token isKindOfClass:[MulleCppToken class]]);

   // TODO: treat lozenge string
   exists = NO;
   if( [token isString])
   {
      if( [argumentTokens count] != 1)
         [NSException raise:MulleCppSyntaxException
                     format:@"%@ requires one argument", [self name]];
      filename = [token object];
      if( [cpp pathOfQuoteFileNamed:filename
           translationUnitDirectory:[[[cpp currentFileTokenEnumerator] file] directory]
                     isSystemHeader:NULL])
         exists = YES;
   }
   else
   {
      [NSException raise:MulleCppSyntaxException
                  format:@"%@ requires a string as argument", [self name]];
      if( [cpp pathOfLozengeFileNamed:filename
             translationUnitDirectory:nil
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
