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
#import "MulleCppToken.h"


#ifdef DEBUG
# define TRACE_MACRO
# define TRACE_TOKEN( token)  NSLog( @"ENUMERATOR: %@", token ? token : @"nil")
#else
# define TRACE_TOKEN( token)
#endif


@implementation MulleCppMacro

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


@implementation MulleCppTokenEnumerator

- (void) dealloc
{
   [_roverStack release];
   [_rover release];
   [_name release];
   [super dealloc];
}


- (id) nextObject
{
   MulleCppToken    *token;
   MulleCppMacro    *macro;
   NSString         *s;
   NSEnumerator     *rover;
   NSMutableArray   *arguments;
   NSMutableArray   *argumentTokens;
   NSUInteger       i;
   lexer_opcode_t   terminator;

next_token:
   token = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
   if( ! token)
   {
      if( [self popEnumerator])
         goto next_token;
      TRACE_TOKEN( token);
      return( token);
   }

   /*
    * Do macro expansion, recursively
    */
   if( ! [token isIdentifier])
   {
      TRACE_TOKEN( token);
      return( token);
   }

   s = [token object];
   assert( s); // impossible to get an invalid identifier

   // https://gcc.gnu.org/onlinedocs/cpp/Self-Referential-Macros.html#Self-Referential-Macros
   if( [s isEqualToString:_name])
   {
      TRACE_TOKEN( token);
      return( token);
   }
   // check if the identifier is a known define
   assert( _cpp);
   macro = [_cpp macroForKey:s];
   if( ! macro)
   {
      TRACE_TOKEN( token);
      return( token);
   }
   // the define expands into a token stream, if this is an object
   // macro (no arguments), we just push its enumerator
   if( [macro isObjectMacro])
   {
      rover = [macro tokenEnumeratorWithCpp:_cpp
                                  arguments:nil];
      [self pushEnumerator:rover];
      goto next_token;
   }

   //
   // must be a macro call, so figure out the parameters to push
   //
   assert( [macro isFunctionMacro]);

   // skip whitespace, multiline is OK
   do
      token = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
   while( [token isSpace]);

   // expect '('
   if( [token opcode] != lexer_parenthesis_l)
      [NSException raise:NSGenericException
                  format:@"Expected '("];

   // grab tokens
   arguments      = [NSMutableArray array];
   argumentTokens = [NSMutableArray array];
   for(;;)
   {
      token      = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
      terminator = [token opcode];
      switch( terminator)
      {
      case 0  :
         // means we are at EOF here
         [NSException raise:NSGenericException
                     format:@"closing ')' expected"];
         [argumentTokens addObject:token];
         break;

      // expect ',' or ')'
      case eof :
         [NSException raise:NSGenericException
                     format:@"missing argument"];

      case whitespace  :
      case eol_comment :
      case multiline_comment :
         // skip space when leading
         if( [arguments count])
      default :
            [argumentTokens addObject:token];
         break;

      case lexer_parenthesis_r :
      case lexer_comma         :
         // get rid of trailing whitespace
         while( token = [argumentTokens lastObject])
         {
            if( ! [token isSpace])
               break;
            [argumentTokens removeLastObject];
         }
         // no arguments before comma is apparently OK

         // set tokens as arguments[ i]
         [arguments addObject:argumentTokens];
         if( terminator == lexer_parenthesis_r)
         {
            rover = [macro tokenEnumeratorWithCpp:_cpp
                                        arguments:arguments];
            [self pushEnumerator:rover];
            goto next_token;
         }
         argumentTokens = [NSMutableArray array];
      }
   }
}

- (NSUInteger) roverDepth
{
   NSUInteger   count;

   count  = [self->_roverStack count];
   count += self->_rover ? 1 : 0;
   return( count);
}


- (void) pushEnumerator:(NSEnumerator *) rover
{
   NSParameterAssert( [rover isKindOfClass:[NSEnumerator class]]);

#ifdef TRACE_MACRO
   NSLog( @"MACRO push    %@ (%ld->%ld)", _name ? _name : @"<array>",
               (long) [self roverDepth],
               (long) [self roverDepth] + 1);
#endif
   if( self->_rover)
   {
      if( ! self->_roverStack)
         self->_roverStack = [NSMutableArray new];
      [self->_roverStack mulleAddRetainedObject:self->_rover];
   }

   self->_rover = [rover retain];
   self->_IMP   = [rover methodForSelector:@selector( nextObject)];
}


static id   nil_nextObject( id self, SEL _cmd, void *param)
{
   return( nil);
}


- (NSEnumerator *) popEnumerator
{
   NSEnumerator   *rover;

#ifdef TRACE_MACRO
   if( self->_rover)
      NSLog( @"MACRO pop     %@ (%ld->%ld)", _name ? _name : @"<array>",
                  (long) [self roverDepth],
                  (long) [self roverDepth] -1);
#endif

   [self->_rover autorelease];

   rover  = [self->_roverStack mulleRemoveLastObject];

   self->_rover = [rover retain];
   self->_IMP   = [rover methodForSelector:@selector( nextObject)];

   if( ! self->_IMP)
      self->_IMP = nil_nextObject;

   return( rover);
}

@end


@implementation NSArray( MulleCppTokenEnumerator)

- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
{
   MulleCppTokenEnumerator   *rover;

   rover = [[MulleCppTokenEnumerator new] autorelease];
   [rover setCpp:cpp];

   [rover pushEnumerator:[self objectEnumerator]];

   return( rover);
}

@end
