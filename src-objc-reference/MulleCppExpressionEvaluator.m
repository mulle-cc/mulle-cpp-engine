//
//  MulleCppFile+Expression.m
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
#import "MulleCppExpressionEvaluator.h"

#import "import-private.h"

#import "MulleCpp.h"
#import "NSException+MulleCpp.h"


#ifdef DEBUG
# define TRACE_EVAL
#endif


@implementation MulleCppExpressionEvaluator



static lexer_code_t
   MulleCppExpressionEvaluatorSkipSpace( MulleCppExpressionEvaluator *self)
{
   lexer_code_t   code;

   for(;;)
   {
      code = [self->_token tokenCode];
      if( ! lexer_code_is_space( code))
         break;
      self->_token = [self->_rover nextObject];
   }
   return( code);
}


//
// _token must be set already on entry
// _token will be the next to parse on exit
//
- (NSInteger) evaluateDefinedExpression
{
   BOOL           inParentheses;
   NSString       *identifier;
   NSInteger      value;
   lexer_code_t   code;

   code          = MulleCppExpressionEvaluatorSkipSpace( self);
   inParentheses = (code == lexer_parenthesis_l);

   if( inParentheses)
   {
      _token = [_rover nextObject];
      code   = MulleCppExpressionEvaluatorSkipSpace( self);
   }

   if( code != lexer_identifier)
      [NSException raise:MulleCppSyntaxException
                  format:@"identifier expression expected after defined"];
   identifier = [_token object];
   value      = [_cpp macroForKey:identifier] ? 1 : 0;
   _token     = [_rover nextObject];

   if( inParentheses)
   {
      code = MulleCppExpressionEvaluatorSkipSpace( self);

      if( code != lexer_parenthesis_r)
         [NSException raise:MulleCppSyntaxException
                  format:@"')'  missing to close defined"];
      _token = [_rover nextObject];
   }

   return( value);
}


- (NSInteger) evaluateMacro:(MulleCppMacro *) macro
{
   MulleCppTokenEnumerator   *rover;
   MulleCppToken             *token;
   NSString                  *key;
   NSArray                   *tokens;
   NSInteger                 value;

   //
   // want expanded tokens, so set up new tokenEnumerator
   // we need a new wrapping one to get the recursion protection and the
   // recursive macro expansion
   //
   rover = [[MulleCppTokenEnumerator new] autorelease];
   [rover setReuseTokens:[self->_rover reuseTokens]];
   [rover setCpp:self->_cpp];

   // this should now consume either just the 'X' token or the X( a, b)
   // call
   [rover pushEnumerator:[rover enumerateTokensOfMacro:macro]];

   // get fully expanded macros, thes should not undergo macro extension
   // again though, so we set _cpp to nil. This also precludes defined(x) in
   // the macro text from being evaluated, but that's par for the course
   //
   tokens = [rover allObjects];
   value  = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens];

   _token = [_rover nextObject];

   return( value);
}


//
// _token must be set already on entry
// _token will be the next to parse on exit
//
- (NSInteger) evaluateUnaryIntegerExpression
{
   lexer_code_t   code;
   MulleCppMacro  *macro;
   NSInteger      right;
   NSInteger      value;
   NSString       *identifier;

skip_space:
   code = [_token tokenCode];
   switch( code)
   {
   case lexer_whitespace        :
   case lexer_newline           :
   case lexer_multiline_comment :
   case lexer_eol_comment       :
      _token = [_rover nextObject];
      goto skip_space;

   case lexer_identifier         :
      // https://gcc.gnu.org/onlinedocs/cpp/If.html#If
      identifier = [_token object];
      if( [identifier isEqualToString:@"defined"])
      {
         _token = [_rover nextObject];
         value  = [self evaluateDefinedExpression];
      }
      else
      {
         // if we get an identifier here it's undefined (see cpp spec)
         macro = [self->_cpp macroForKey:identifier];
         if( macro)
         {
            value = [self evaluateMacro:macro];
         }
         else
         {
            _token = [_rover nextObject];
            value  = 0;
         }
      }
      break;

   case 0  :
      [NSException raise:MulleCppSyntaxException
                  format:@"integer expression expected"];

   default :
      [NSException raise:MulleCppSyntaxException
                  format:@"integer expression expected instead of %@ (code=%lx)",
                           _token, code];

   case lexer_parenthesis_l :
      value  = [self evaluateIntegerExpression];
      code   = MulleCppExpressionEvaluatorSkipSpace( self);
      if( code != lexer_parenthesis_r)
         [NSException raise:MulleCppSyntaxException
                     format:@"closing ')' for open '(' expected"];
      _token = [_rover nextObject];
      break;

   case lexer_integer   :
      value  = [[_token object] integerValue];
      _token = [_rover nextObject];
      break;

   case lexer_exclamation   :
      _token = [_rover nextObject];
      right  = [self evaluateUnaryIntegerExpression];
      value  = ! right;
      break;

   case lexer_tilde         :
      _token = [_rover nextObject];
      right  = [self evaluateUnaryIntegerExpression];
      value  = ~ right;
      break;

   case lexer_plus          :
      _token = [_rover nextObject];
      right  = [self evaluateUnaryIntegerExpression];
      value  = right;
      break;

   case lexer_minus         :
      _token = [_rover nextObject];
      right  = [self evaluateUnaryIntegerExpression];
      value  = - right;
      break;
   }

#ifdef TRACE_EVAL
   if( lexer_code_is_operator( code))
      fprintf( stderr, "EXPRESSION result: %s %ld = %ld\n",
                  lexer_operator_code_c_string_description( code),
                  (long) right,
                  (long) value);
   else
      fprintf( stderr, "EXPRESSION value: %ld\n", (long) value);
#endif
   return( value);
}


static NSInteger   evaluateBinaryOpcode( lexer_code_t code,
                                         NSInteger left,
                                         NSInteger right)
{
   NSInteger   value;

   switch( code)
   {
   default :
      [NSException raise:MulleCppSyntaxException
                  format:@"integer operator expected"];

   case lexer_plus :
      value = left + right;
      break;

   case lexer_minus :
      value = left - right;
      break;

   case lexer_star :
      value = left * right;
      break;

   case lexer_slash :
      if( ! right)
         [NSException raise:MulleCppDivisionByZeroException
                     format:@"division by zero in preprocessor expansion"];
      value = left / right;
      break;

   case lexer_percent :
      if( ! right)
         [NSException raise:MulleCppDivisionByZeroException
                     format:@"division by zero in preprocessor expansion"];
      value = left % right;
      break;

   case lexer_comma :
      value = right;
      break;

   case lexer_ampersand :
      value = left & right;
      break;

   case lexer_bar  :
      value = left | right;
      break;

   case lexer_circonflex  :
      value = left ^ right;
      break;

   case lexer_ampersand_ampersand  :
      value = left && right;
      break;

   case lexer_bar_bar :
      value = left || right;
      break;

   case lexer_lt  :
      value = left < right;
      break;

   case lexer_gt  :
      value = left > right;
      return( value);

   case lexer_lt_lt  :
      if( right < 0)
         value = left >> -right; // sic
      else
         value = left << right;
      break;

   case lexer_gt_gt  :
      if( right < 0)
         value = left << -right;  // sic
      else
         value = left >> right;
      break;

   case lexer_lt_eq  :
      value = left <= right;
      break;

   case lexer_gt_eq  :
      value = left >= right;
      break;

   case lexer_eq_eq  :
      value = left == right;
      break;

   case lexer_exclamation_eq  :
      value = left != right;
      break;
   }
#ifdef TRACE_EVAL
   fprintf( stderr, "EXPRESSION result: %ld %s %ld = %ld\n",
                    (long) left,
                    lexer_operator_code_c_string_description( code),
                    (long) right,
                    (long) value);
#endif
      return( value);
}


static NSInteger   evaluateTernaryOpcode( lexer_code_t code,
                                          lexer_code_t opcode2,
                                          NSInteger left,
                                          NSInteger middle,
                                          NSInteger right)
{
   NSInteger   value;

   if( ! (code == lexer_questionmark && opcode2 == lexer_colon))
      [NSException raise:MulleCppSyntaxException
                  format:@"malformed ternary expression ?: "];

   value = left ? middle : right;

#ifdef TRACE_EVAL
   fprintf( stderr, "EXPRESSION result: %ld ? %ld : %ld = %ld\n",
                    (long) left,
                    (long) middle,
                    (long) right,
                    (long) value);
#endif
   return( value);
}


//
// _token must be set already
//
- (NSInteger) evaluateIntegerExpressionMinimumPrecedence:(NSInteger) min_precedence
{
   int              precedence;
   MulleTokenCode   code;
   MulleTokenCode   opcode2;
   MulleCppToken    *operator;
   MulleCppToken    *operator2;
   NSInteger        left;
   NSInteger        middle;
   NSInteger        right;

   left = [self evaluateUnaryIntegerExpression];
   for(;;)
   {
      for(;;)
      {
         code = [_token tokenCode];
         if( ! lexer_code_is_space( code))
            break;
         _token = [_rover nextObject];
      }

      /* start of preempt */
      /* the read token must be preserved though */
      if( ! lexer_code_is_integer_operator( code) ||
            lexer_code_is_assignment( code))
         return( left);

      precedence = lexer_code_get_operator_precedence( code);
      if( precedence < min_precedence)
         return( left);

      /* end of preempt */
      if( lexer_code_get_operator_associativity( code) == lexer_operator_associativity_left)
         ++precedence;

      _token = [_rover nextObject];

      right = [self evaluateIntegerExpressionMinimumPrecedence:precedence];
      if( lexer_code_is_binary_operator( code))
      {
         left  = evaluateBinaryOpcode( code, left, right);
         continue;
      }

      middle = right;
      for(;;)
      {
         opcode2 = [_token tokenCode];
         if( ! lexer_code_is_space( opcode2))
            break;
         _token = [_rover nextObject];
      }

      if( ! lexer_code_is_ternary_operator( opcode2))
         [NSException raise:MulleCppSyntaxException
                     format:@"second ternary operator expected"];

      _token = [_rover nextObject];

      right = [self evaluateIntegerExpressionMinimumPrecedence:precedence];

      left = evaluateTernaryOpcode( code, opcode2, left, middle, right);
   }
}


- (void) validateNoGarbage
{
   // if tokens remain, we are unhappy
   while( self->_token)
   {
      if( ! [self->_token isSpace])
         [NSException raise:MulleCppSyntaxException
                     format:@"unexpected input '%@' after expression",
                                 self->_token];
      self->_token = [_rover nextObject];
   }
}


//
// _token must NOT be set already
//
- (NSInteger) evaluateIntegerExpression
{
   NSInteger   value;

   // fill _token
   do
      _token = [_rover nextObject];
   while( [_token isSpace]);

   value = [self evaluateIntegerExpressionMinimumPrecedence:0];
   return( value);
}


+ (NSInteger) evaluateIntegerExpressionTokens:(NSArray *) tokens
                                          cpp:(MulleCpp *) cpp
{
   MulleCppExpressionEvaluator   *evaluator;
   NSInteger                     value;

   evaluator         = [[self new] autorelease];
   evaluator->_rover = [tokens objectEnumerator];
   evaluator->_cpp   = cpp;

   value = [evaluator evaluateIntegerExpression];
   [evaluator validateNoGarbage];
   return( value);
}


+ (NSInteger) evaluateIntegerExpressionTokens:(NSArray *) tokens
{
   return( [self evaluateIntegerExpressionTokens:tokens
                                             cpp:nil]);
}

@end
