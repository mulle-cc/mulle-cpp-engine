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
   return( _parameters != nil);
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
   NSMutableArray   *tokens;
   NSArray          *argumentTokens;
   NSUInteger       i;
   NSUInteger       n;
   NSUInteger       m;
   NSString         *parameter;
   id               key;

   n = [_parameters count];
   m = [arguments count];
   if( ! n && ! m)
      return( self->_tokens);

   if( m < n)
      [NSException raise:NSGenericException
                  format:@"too few arguments"];
   if( m > n && ! _variadic)
      [NSException raise:NSGenericException
                  format:@"too many arguments"];

   //
   // convert token stream..
   //
   tokens = [NSMutableArray array];
   for( token in self->_tokens)
   {
      if( ! [token isIdentifier])
         goto add_token;

      key = [token object];
      for( i = 0; i < n; i++)
      {
         parameter = [_parameters objectAtIndex:i];
         if( [key isEqualToString:parameter])
         {
            argumentTokens = [arguments objectAtIndex:i];
            [tokens addObjectsFromArray:argumentTokens];
            goto next_token;
         }
      }
      if( _variadic && [key isEqualToString:@"__VA__ARGS__"])
      {
         for( i = n; i < m; i++)
         {
            argumentTokens = [arguments objectAtIndex:i];
            [tokens addObjectsFromArray:argumentTokens];
         }
         goto next_token;
      }

add_token:
      [tokens addObject:token];
next_token:
      ;
   }
   return( nil);
}


- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
                                arguments:(NSArray *) arguments
{
   MulleCppMacroTokenEnumerator   *rover;
   NSArray                        *tokens;

   rover = [[MulleCppMacroTokenEnumerator new] autorelease];
   [rover setCpp:cpp];
   [rover setMacro:self];

   tokens = [self expandedTokensWithArguments:arguments];
   [rover setTokens:tokens];

   [rover pushEnumerator:[self->_tokens objectEnumerator]];

   return( rover);
}

@end


@implementation MulleCppMacroTokenEnumerator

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
      return( token);
   }

   /*
    * Do macro expansion, recursively
    */
loop:
   if( ! [token isIdentifier])
      return( token);

   s = [token object];
   assert( s); // impossible to get an invalid identifier

   // check if the identifier is a known define
   macro = [_cpp macroForKey:s];
   if( ! macro)
      return( token);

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
   // skip whitespace
   do
      token = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
   while( [token isSpace]);

   // grab tokens
   arguments      = [NSMutableArray array];
   argumentTokens = [NSMutableArray array];
   for(;;)
   {
      token      = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
      terminator = [token opcode];
      switch( terminator)
      {
      // expect ',' or ')'
      case eof :
            [NSException raise:NSGenericException
                        format:@"missing argument"];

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

         // next argument
         argumentTokens = [NSMutableArray array];
      }
      [argumentTokens addObject:token];
   }
}


- (void) pushEnumerator:(NSEnumerator *) rover
{
   if( self->_rover)
   {
      if( ! self->_roverStack)
         self->_roverStack = [NSMutableArray new];
      [self->_roverStack addObject:self->_rover];
   }
   self->_rover = rover;
   self->_IMP   = [rover methodForSelector:@selector( nextObject)];
}


- (NSEnumerator *) popEnumerator
{
   NSEnumerator   *rover;

   rover  = [_roverStack mulleRemoveLastObject];
   _rover = rover;
   return( rover);
}
@end
