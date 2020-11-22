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

#import "NSException+MulleCpp.h"


#ifdef DEBUG
# define TRACE_EVAL
#endif


@implementation MulleCppExpressionEvaluator

//
// _token must be set already
//
- (NSInteger) evaluateUnaryIntegerExpression
{
   NSInteger         right;
   NSInteger         value;
   lexer_opcode_t    opcode;

skip_space:
   opcode = [_token opcode];
   switch( opcode)
   {
   case lexer_whitespace        :
   case lexer_newline           :
   case lexer_multiline_comment :
   case lexer_eol_comment       :
      _token = [_rover nextObject];
      goto skip_space;

   case lexer_identifier         :
      // https://gcc.gnu.org/onlinedocs/cpp/If.html#If
      value = 0;
      _token = [_rover nextObject];
      break;

   default :
      [NSException raise:MulleCppSyntaxException
                  format:@"integer expression expected instead of %@ (opcode=%lx)",
                           _token, opcode];

   case lexer_parenthesis_l :
      //_token = [_rover nextObject];
      value = [self evaluateIntegerExpression];
      for(;;)
      {
         opcode = [_token opcode];
         if( ! lexer_opcode_is_space( opcode))
            break;
         _token = [_rover nextObject];
      }

      if( opcode != lexer_parenthesis_r)
         [NSException raise:MulleCppSyntaxException
                     format:@"closing ')' for open '(' expected"];
      _token = [_rover nextObject];
      break;

   case lexer_integer   :
      value = [[_token object] integerValue];
      _token = [_rover nextObject];
      break;

   case lexer_exclamation   :
      _token = [_rover nextObject];
      right = [self evaluateUnaryIntegerExpression];
      value = ! right;
      break;

   case lexer_tilde         :
      _token = [_rover nextObject];
      right = [self evaluateUnaryIntegerExpression];
      value = ~ right;
      break;

   case lexer_plus          :
      _token = [_rover nextObject];
      right = [self evaluateUnaryIntegerExpression];
      value = right;
      break;

   case lexer_minus         :
      _token = [_rover nextObject];
      right = [self evaluateUnaryIntegerExpression];
      value = - right;
      break;
   }

#ifdef TRACE_EVAL
   if( lexer_opcode_is_operator( opcode))
      fprintf( stderr, "EXPRESSION result: %s %ld = %ld\n",
                  lexer_operator_c_string_description( opcode),
                  (long) right,
                  (long) value);
   else
      fprintf( stderr, "EXPRESSION value: %ld\n", (long) value);
#endif
   return( value);
}


static NSInteger   evaluateBinaryOpcode( lexer_opcode_t opcode,
                                         NSInteger left,
                                         NSInteger right)
{
   NSInteger   value;

   switch( opcode)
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
                    lexer_operator_c_string_description( opcode),
                    (long) right,
                    (long) value);
#endif
      return( value);
}


static NSInteger   evaluateTernaryOpcode( lexer_opcode_t opcode,
                                          lexer_opcode_t opcode2,
                                          NSInteger left,
                                          NSInteger middle,
                                          NSInteger right)
{
   NSInteger   value;

   if( ! (opcode == lexer_questionmark && opcode2 == lexer_colon))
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
   lexer_opcode_t   opcode;
   lexer_opcode_t   opcode2;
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
         opcode = [_token opcode];
         if( ! lexer_opcode_is_space( opcode))
            break;
         _token = [_rover nextObject];
      }

      /* start of preempt */
      /* the read token must be preserved though */
      if( ! lexer_opcode_is_integer_operator( opcode) ||
            lexer_opcode_is_assignment( opcode))
         return( left);

      precedence = lexer_opcode_get_operator_precedence( opcode);
      if( precedence < min_precedence)
         return( left);

      /* end of preempt */
      if( lexer_opcode_get_operator_associativity( opcode) == lexer_left)
         ++precedence;

      _token = [_rover nextObject];

      right = [self evaluateIntegerExpressionMinimumPrecedence:precedence];
      if( lexer_opcode_is_binary_operator( opcode))
      {
         left  = evaluateBinaryOpcode( opcode, left, right);
         continue;
      }

      middle = right;
      for(;;)
      {
         opcode2 = [_token opcode];
         if( ! lexer_opcode_is_space( opcode))
            break;
         _token = [_rover nextObject];
      }

      if( ! lexer_opcode_is_ternary_operator( opcode2))
         [NSException raise:MulleCppSyntaxException
                     format:@"second ternary operator expected"];

      _token = [_rover nextObject];

      right = [self evaluateIntegerExpressionMinimumPrecedence:precedence];

      left = evaluateTernaryOpcode( opcode, opcode2, left, middle, right);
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

   // if tokens remain, we are unhappy
   while( self->_token)
   {
      if( ! [self->_token isSpace])
         [NSException raise:MulleCppSyntaxException
                     format:@"unexpected input %@ after expression",
                                 self->_token];
      self->_token = [_rover nextObject];
   }
   return( value);
}


+ (NSInteger) evaluateIntegerExpressionTokens:(NSArray *) tokens
{
   MulleCppExpressionEvaluator   *evaluator;
   NSInteger                     value;

   evaluator         = [[self new] autorelease];
   evaluator->_rover = [tokens objectEnumerator];
   value = [evaluator evaluateIntegerExpression];
   return( value);
}

@end
