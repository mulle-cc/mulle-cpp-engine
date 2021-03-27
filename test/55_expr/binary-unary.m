#import <MulleCPreprocessor/MulleCPreprocessor.h>


static lexer_code_t   unary_operators[] =
{
   lexer_minus,
   lexer_plus,
   lexer_exclamation,       // test separately
   lexer_tilde,
};


//
// all binary operators that evaluateIntegerExpression should evaluate for
// cpp
//
static lexer_code_t   binary_operators[] =
{
   lexer_circonflex,
   lexer_comma,
   lexer_gt,
   lexer_lt,
   lexer_minus,
//   lexer_percent,
   lexer_plus,
//   lexer_slash,       // test separately
   lexer_star,

   lexer_ampersand_ampersand,
   lexer_bar_bar,
   lexer_eq_eq,
   lexer_gt_eq,
   lexer_gt_gt,
   lexer_lt_eq,
   lexer_lt_lt,
   lexer_exclamation_eq
};


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   NSInteger                 result;
   MulleCppToken             *nr1;
   MulleCppToken             *nr2;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   MulleCppToken             *op3;
   NSInteger                 i;
   NSInteger                 j;
   lexer_code_t            *p;
   lexer_code_t            *q;
   lexer_code_t            *r;
   lexer_code_t            *sentinel_b;
   lexer_code_t            *sentinel_u;
   NSArray                   *tokens;

   tu       = [MulleCppFile object];

   sentinel_b = &binary_operators[ sizeof( binary_operators) / sizeof( *p)];
   sentinel_u = &unary_operators[ sizeof( unary_operators) / sizeof( *q)];

   p = unary_operators;
   while( p < sentinel_u)
   {
      op1 = [[MulleCppToken newWithTokenCode:*p++] autorelease];
      q   = binary_operators;
      while( q < sentinel_b)
      {
         op2 = [[MulleCppToken newWithTokenCode:*q++] autorelease];
         r   = unary_operators;
         while( r < sentinel_u)
         {
            op3 = [[MulleCppToken newWithTokenCode:*r++] autorelease];

            for( i = 0; i <= 1; i++)
            {
               nr1 = [[MulleCppIntegerToken newWithObject:@( i)] autorelease];
               for( j = 0; j <= 1; j++)
               {
                  nr2    = [[MulleCppIntegerToken newWithObject:@( j)] autorelease];
                  tokens = @[ op1, nr1, op2, op3, nr2];
                  result = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens];
                  printf( "%s %ld %s %s %ld = %ld\n",
                                 [[op1 description] UTF8String],
                                 (long) i,
                                 [[op2 description] UTF8String],
                                 [[op3 description] UTF8String],
                                 (long) j,
                                 (long) result);
               }
            }
         }
      }
   }
   return( 0);
}
