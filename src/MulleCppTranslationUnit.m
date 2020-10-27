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
#import "MulleCppTranslationUnit.h"

#import "import-private.h"

#import "MulleCppTranslationUnit+Directive.h"
#import "MulleCppTranslationUnit+Pragma.h"
#import "NSString+LexerRanges.h"
#import "MulleCpp.h"
#import "MulleCppToken.h"
#import "MulleCppTokenEnumerator.h"
#import "MulleCppMacro.h"
#import "cpp-lexer.h"


@implementation MulleCppIf

+ (instancetype) newWithLine:(uintptr_t) line
{
   MulleCppIf   *ifMemo;

   ifMemo = NSAllocateObject( self, 0, NULL);
   ifMemo->_line = line;
   return( ifMemo);
}

@end



@implementation MulleCppTranslationUnit

+ (void) initialize
{
   [self initializeDirectives];
   [self initializePragmas];
}


- (instancetype) initWithData:(NSData *) data
{
   if( ! data)
      return( nil);

   lexer_init( &_lexer, [data bytes], [data length]);
   _MulleCppReuseTokensInit( &_reuseTokens);

   return( self);
}


- (instancetype) initWithUTF8Data:(struct mulle_utf8_data) data
{
   lexer_init( &_lexer, data.characters, data.length);
   _MulleCppReuseTokensInit( &_reuseTokens);

   return( self);
}


- (instancetype) initWithCString:(char *) s
{
   if( ! s)
      return( nil);
   return( [self initWithUTF8Data:mulle_utf8_data_make( (mulle_utf8_t *) s, strlen( s))]);
}


- (instancetype) initWithString:(NSString *) s;
{
   NSData   *data;

   data = [s dataUsingEncoding:NSUTF8StringEncoding];
   return( [self initWithData:data]);
}


- (void) dealloc
{
   MulleCppReuseTokensDone( &_reuseTokens);
   [_lexerReuseToken release];

   [_ifStack release];
   [_tokenRover release];

   // the lexer data can only be thrown away here, as we
   // share it possibly using "-data"
   lexer_done( &_lexer);

   [super dealloc];
}


- (NSInteger) line
{
   NSInteger   line;

   line  = _lexer_get_current_line( &self->_lexer);
   return( line);
}

- (NSData *) data
{
   return( [[[NSData alloc] mulleInitWithBytesNoCopy:self->_lexer.file_start
                                              length:self->_lexer.file_end - self->_lexer.file_start
                                               owner:self] autorelease]);
}

/*
 *
 */
- (void) expandTokens:(NSMutableArray *) tokens
           parameters:(NSArray *) parameters
            arguments:(NSArray *) arguments
{
   MulleCppMacro  *macro;
   MulleCppToken  *token;
   NSUInteger     i, n;
   NSUInteger     j;
   NSUInteger     depth;
   NSArray        *other;
   NSString       *key;

   depth = 0;
   n     = [tokens count];

   for( i = 0; i < n; i++)
   {
      token = [tokens objectAtIndex:i];
      switch( [token tokenType])
      {
      default :
         depth = 0;
         continue;

      case MulleCppIdentifierTokenType :
         key = [token object];
         if( parameters)
         {
            j = [parameters indexOfObject:key];
            if( j != NSNotFound)
            {
               other = [arguments objectAtIndex:j];
               [tokens replaceObjectsInRange:NSMakeRange( i, 1)
                        withObjectsFromArray:other];
               --i;  // continue expansion in same place
               continue;
            }
         }

         assert( self->_cpp);
         macro = [self->_cpp macroForKey:key];
         if( ! macro)
         {
            depth = 0;
            continue;
         }

         other = [macro tokens];
         if( [macro isObjectMacro])
         {
            [tokens replaceObjectsInRange:NSMakeRange( i, 1)
                     withObjectsFromArray:other];
            --i;  // continue expansion in same place
            continue;
         }
         // expand function macro
         // TODO
         abort();

      case MulleCppSimpleTokenType :
         switch( [token opcode])
         {
         default              :
            depth = 0;
            continue;
         case lexer_hash      :  // stringize
         case lexer_hash_hash :  // concat
            ;
         }

      }
      if( [token isIdentifier])
         return;
   }
}


- (void) lexerLoop
{
   IMP             tokenIMP;
   MulleCppToken   *token;

   tokenIMP = [self methodForSelector:@selector( nextObject)];
   while( token = (void *) MulleObjCIMPCall0( tokenIMP, self, @selector( nextObject)))
   {
   }
}


- (void) removeTrailingSpaceTokensFromArray:(NSMutableArray *) array
{
   MulleCppToken   *token;

   for(;;)
   {
      token = [array lastObject];
      if( ! [token isSpace])
         return;
      [array removeLastObject];
   }
}


- (NSInteger) evaluateUnaryIntegerExpression:(NSEnumerator *) rover
{
   NSInteger         value;
   lexer_opcode_t    opcode;

skip_space:
   opcode = [_currentExpressionToken opcode];
   switch( opcode)
   {
   case whitespace        :
   case newline           :
   case multiline_comment :
   case eol_comment       :
      _currentExpressionToken = [rover nextObject];
      goto skip_space;

   default :
      [NSException raise:NSGenericException
                  format:@"integer expression expected instead of %@ (opcode=%lx)",
                           _currentExpressionToken, opcode];

   case lexer_parenthesis_l :
      _currentExpressionToken = [rover nextObject];
      value = [self evaluateIntegerExpression:rover];
      for(;;)
      {
         opcode = [_currentExpressionToken opcode];
         if( ! lexer_opcode_is_space( opcode))
            break;
         _currentExpressionToken = [rover nextObject];
      }

      if( opcode != lexer_parenthesis_r)
         [NSException raise:NSGenericException
                     format:@"closing')' expected"];
      break;

   case integer   :
      value = [[_currentExpressionToken object] integerValue];
      break;

   case lexer_exclamation   :
      value = [self evaluateIntegerExpression:rover];
      value = ! value;
      break;

   case lexer_tilde         :
      value = [self evaluateIntegerExpression:rover];
      value = ~ value;
      break;

   case lexer_plus          :
      value = [self evaluateIntegerExpression:rover];
      value = - value;
      break;


   case lexer_minus         :
      value = [self evaluateIntegerExpression:rover];
      value = - value;
      break;
   }

   _currentExpressionToken = [rover nextObject];
   return( value);
}


static NSInteger   evaluateBinaryOpcode( lexer_opcode_t opcode, NSInteger left, NSInteger right)
{
   NSInteger   value;

   switch( opcode)
   {
   default :
      [NSException raise:NSGenericException
                  format:@"integer operator expected"];

   case lexer_plus :
      value = left + right;
      return( value);

   case lexer_minus :
      value = left - right;
      return( value);

   case lexer_star :
      value = left * right;
      return( value);

   case lexer_slash :
      if( ! right)
         [NSException raise:NSGenericException
                     format:@"division by 0"];
      value = left / right;
      return( value);

   case lexer_percent :
      if( ! right)
         [NSException raise:NSGenericException
                     format:@"division by 0"];
      value = left % right;
      return( value);

   case lexer_comma :
      value = right;
      return( value);

   case lexer_ampersand :
      value = left & right;
      return( value);

   case lexer_bar  :
      value = left | right;
      return( value);

   case lexer_circonflex  :
      value = left ^ right;
      return( value);

   case lexer_ampersand_ampersand  :
      value = left && right;
      return( value);

   case lexer_bar_bar :
      value = left || right;
      return( value);

   case lexer_lt  :
      value = left < right;
      return( value);

   case lexer_gt  :
      value = left > right;
      return( value);

   case lexer_lt_lt  :
      value = left << right;
      return( value);

   case lexer_gt_gt  :
      value = left >> right;
      return( value);

   case lexer_lt_eq  :
      value = left <= right;
      return( value);

   case lexer_gt_eq  :
      value = left >= right;
      return( value);

   case lexer_eq_eq  :
      value = left == right;
      return( value);

   case lexer_exclamation_eq  :
      value = left != right;
      return( value);
   }
}


static NSInteger   evaluateTernaryOpcode( lexer_opcode_t opcode,
                                          lexer_opcode_t opcode2,
                                          NSInteger left,
                                          NSInteger middle,
                                          NSInteger right)
{
   NSInteger   value;

   if( ! (opcode == lexer_questionmark && opcode2 == lexer_colon))
      [NSException raise:NSGenericException
                  format:@"malformed ternary expression ?: "];

   value = left ? middle : right;
   return( value);
}


- (NSInteger) evaluateIntegerExpression:(NSEnumerator *) rover
                      minimumPrecedence:(NSInteger) min_precedence
{
   MulleCppToken    *operator;
   lexer_opcode_t   opcode;
   MulleCppToken    *operator2;
   lexer_opcode_t   opcode2;
   NSInteger        left;
   NSInteger        middle;
   NSInteger        right;
   int              min_precedence;
   int              precedence;

   left = [self evaluateUnaryIntegerExpression:rover];
   for(;;)
   {
      for(;;)
      {
         opcode = [_currentExpressionToken opcode];
         if( ! lexer_opcode_is_space( opcode))
            break;
         _currentExpressionToken = [rover nextObject];
      }

      /* start of preempt */
      /* the read token must be preserved though */
      if( ! lexer_opcode_is_integer_operator( opcode))
         return( left);

      precedence = lexer_opcode_get_operator_precedence( opcode);
      if( precedence < min_precedence)
         return( left);

      /* end of preempt */
      if( lexer_opcode_get_operator_associativity( opcode) == lexer_left)
         ++precedence;

      _currentExpressionToken = [rover nextObject];

      right = [self evaluateIntegerExpression:rover
                            minimumPrecedence:precedence];
      if( lexer_opcode_is_binary_operator( opcode))
      {
         left  = evaluateBinaryOpcode( opcode, left, right);
         continue;
      }

      middle = right;
      for(;;)
      {
         opcode2 = [_currentExpressionToken opcode];
         if( ! lexer_opcode_is_space( opcode))
            break;
         _currentExpressionToken = [rover nextObject];
      }

      if( ! lexer_opcode_is_ternary_operator( opcode2))
         [NSException raise:NSGenericException
                     format:@"second ternary operator expected"];

      _currentExpressionToken = [rover nextObject];

      right = [self evaluateIntegerExpression:rover
                            minimumPrecedence:precedence];

      left = evaluateTernaryOpcode( opcode, opcode2, left, middle, right);
   }
}

- (NSInteger) evaluateIntegerExpression:(NSEnumerator *) rover
{
   // fill _currentExpressionToken
   do
      _currentExpressionToken = [rover nextObject];
   while( [_currentExpressionToken isSpace]);

   return( [self evaluateIntegerExpression:rover
                        minimumPrecedence:0]);
}

- (NSEnumerator *) enumerateTokensInArray:(NSArray *) tokens
{
   return( [tokens tokenEnumeratorWithCpp:_cpp]);
}

//
// expandMacro will produce an enumerator for _tokenRover
//
- (NSEnumerator *) enumerateTokensOfMacro:(MulleCppMacro *) macro
{
   id               tokens;
   MulleCppMacro    *subMacro;
   MulleCppToken    *token;
   NSEnumerator     *rover;
   NSMutableArray   *arguments;
   NSString         *key;

   if( [macro isObjectMacro])
      return( [macro tokenEnumeratorWithCpp:_cpp
                                  arguments:nil]);
   // parse '(' <token>+, ... ') and then use this to invoke
   //
   // parse  #define X(a,b) as '(' <identifier> ',' ...) <identifier>
   // or  #define X
   //
   lexer_skip_space( &self->_lexer);
   if( _lexer_get_opcode( &self->_lexer) != lexer_parenthesis_l)
      [NSException raise:NSGenericException
                  format:@"'(' expected"];

   arguments = [NSMutableArray array];
   tokens    = [NSMutableArray array];
   for(;;)
   {
      lexer_skip_space( &self->_lexer);
      switch( _lexer_get_opcode( &self->_lexer))
      {
      case lexer_comma         :
      case lexer_parenthesis_r :
         [self removeTrailingSpaceTokensFromArray:tokens];
         [arguments addObject:tokens];
         if( _lexer_get_opcode( &self->_lexer) == lexer_parenthesis_r)
            return( [macro tokenEnumeratorWithCpp:_cpp
                                        arguments:arguments]);
         tokens = [NSMutableArray array];
         continue;
      }

      token = [MulleCppToken newWithLexer:&self->_lexer];
      if( [token isIdentifier])
      {
         key      = [token object];
         subMacro = [_cpp macroForKey:key];
         if( subMacro)
         {
            [token release];

            rover = [self enumerateTokensOfMacro:subMacro];
            [tokens addObjectsFromArray:[rover allObjects]];
            continue;
         }
      }
      [tokens mulleAddRetainedObject:token];
   }
}


//
// here lexer tokens are read. we ignore comments, interpret '#' directives
// but don't perform conversions to MulleCppToken yet (except if running
// into a #define (probably)
//
- (MulleCppToken *) nextObject
{
   id                  value;
   int                 i;
   lexer_opcode_t      opcode;
   MulleCppMacro       *macro;
   MulleCppToken       *token;
   NSString            *key;
   NSString            *s;
   struct lexer_token  *t;
   uintptr_t           line;

   // the identifiers in the _tokenRover are already fully expanded
   // so don't recheck
next_token:
   if( _tokenRover)
   {
      while( token = [_tokenRover nextObject])
      {
         if( _tokenizesWhitespaceAndComments || ! [token isSpace])
            return( token);
      }
      [_tokenRover autorelease];
      _tokenRover = nil;
   }

   // lex an actual token
   _lexer_next_token( &self->_lexer);
   assert( _lexer_get_opcode( &self->_lexer) != ignored);
   for(;;)
   {
      if( _lexer_get_opcode( &self->_lexer) != cpp)
         goto return_current_token;

      // could be in the ignored path of an #ifdef but we need tokens now
      _lexer_unignore_until_cpp( &self->_lexer);
      if( lexer_skip_space_on_same_line( &self->_lexer) == 0)
      {
         opcode = _lexer_get_opcode( &self->_lexer);
         switch( opcode)
         {
         // extra flag
         case integer : // need a positive integer
            _mulle_cpp_handle_implicit_line( self);
            goto return_current_token;

         case identifier :
            switch( _mulle_cpp_call_directive( &self->_lexer, self))
            {
            case cpp_directive_next_token    : goto next_token;
            case cpp_directive_current_token : goto return_current_token;
            case cpp_directive_continue      : break;
            }
            break;

         default :
            [NSException raise:NSGenericException
                        format:@"invalid preprocessing directive after '#'"];
         }
      }

      // could be old state or just recently set state
      if( _ignoring)
         _lexer_ignore_until_cpp( &self->_lexer);

      // this token read path knows about "ignored"
      do
         _lexer_next_token( &self->_lexer);
      while( _lexer_get_opcode( &self->_lexer) == ignored);
   }

return_current_token:
   if( ! _tokenizesWhitespaceAndComments && _lexer_is_space( &self->_lexer))
      goto next_token;

   token = [MulleCppToken reusableTokenWithLexer:&self->_lexer
                                     reuseTokens:&self->_reuseTokens
                                 allowLexerToken:YES];
   //
   // if it is a pure lexer identifier, we still need to check for macros
   //
   if( ! [token isIdentifier])
      return( token);

   key   = [token object];
   NSParameterAssert( [key isKindOfClass:[NSString class]]);
   macro = [_cpp macroForKey:key];
   if( macro)
   {
      _tokenRover = [[self enumerateTokensOfMacro:macro] retain];
      goto next_token;
   }
   return( token);
}


// the returned token from "nextObject" can be a reuse token, which we
// can't retain, so we copy all tokens instead
- (NSArray *) allObjects
{
   NSMutableArray  *array;
   IMP             impNext;
   SEL             selNext;
   IMP             impAdd;
   SEL             selAdd;
   MulleCppToken   *token;

   array  = [NSMutableArray array];
   selAdd = @selector( mulleAddRetainedObject:);
   impAdd = [array methodForSelector:selAdd];
   selNext = @selector( nextObject);
   impNext = [self methodForSelector:selNext];

   while( token = MulleObjCIMPCall0( impNext, self, selNext))
   {
      token = [token copy];
      MulleObjCIMPCall( impAdd, array, selAdd, token);
   }
   return( array);
}


- (void) checkIfStack
{
   if( ! [_ifStack count])
      return;

   [NSException raise:NSGenericException
               format:@"missing #endif"];
}


static void   *nop( void *self, SEL sel, void *param)
{
   return( 0);
}


- (void) _syncActionIMP
{
   _actionIMP = (IMP) nop;
   if( _target && _action)
   {
      _actionIMP = [_target methodForSelector:_action];
      if( ! _actionIMP)
         [NSException raise:NSGenericException
                     format:@"target/action does not resolve to an actual implementation"];
   }
   _lexer_set_callback( &_lexer, (lexer_callback *) _actionIMP, self, 0);
}


- (void) setTarget:(id) target
{
   _target = target;
   [self _syncActionIMP];
}


- (void) setAction:(SEL) action
{
   _action = action;
   [self _syncActionIMP];
}


- (void) pushRetainedIf:(MulleCppIf *) token
{
   if( ! _ifStack)
      _ifStack = [NSMutableArray new];
   [_ifStack mulleAddRetainedObject:token];
}


- (void) pushIf:(MulleCppIf *) token
{
   if( ! _ifStack)
      _ifStack = [NSMutableArray new];
   [_ifStack addObject:token];
}


- (MulleCppIf *) peekIf
{
   return( [_ifStack lastObject]);
}


- (MulleCppIf *) popIf
{
   return( [_ifStack mulleRemoveLastObject]);
}


- (BOOL) debug
{
   return( _lexer_is_debug( &_lexer) ?  YES : NO);
}


- (void) setDebug:(BOOL) flag
{
#ifdef DEBUG
   _lexer_set_debug( &_lexer, flag);
#endif
}


- (void) fprintf:(FILE *) fp
{
   fprintf( fp, "%s:%lld ", [[self filename] UTF8String], (long long) [self line]);
}

@end
