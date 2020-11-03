#import <MulleCPreprocessor/MulleCPreprocessor.h>


static lexer_opcode_t   unary_operators[] =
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
static lexer_opcode_t   binary_operators[] =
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
   MulleCppTranslationUnit   *tu;
   NSInteger                 result;
   MulleCppToken             *nr1;
   MulleCppToken             *nr2;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   MulleCppToken             *op3;
   NSInteger                 i;
   NSInteger                 j;
   lexer_opcode_t            *p;
   lexer_opcode_t            *q;
   lexer_opcode_t            *r;
   lexer_opcode_t            *sentinel_b;
   lexer_opcode_t            *sentinel_u;
   NSArray                   *tokens;

   tu       = [MulleCppTranslationUnit object];

   sentinel_b = &binary_operators[ sizeof( binary_operators) / sizeof( *p)];
   sentinel_u = &unary_operators[ sizeof( unary_operators) / sizeof( *q)];

   p = unary_operators;
   while( p < sentinel_u)
   {
      op1 = [[MulleCppToken newWithOperatorOpcode:*p++] autorelease];
      q   = binary_operators;
      while( q < sentinel_b)
      {
         op2 = [[MulleCppToken newWithOperatorOpcode:*q++] autorelease];
         r   = unary_operators;
         while( r < sentinel_u)
         {
            op3 = [[MulleCppToken newWithOperatorOpcode:*r++] autorelease];

            for( i = 0; i <= 1; i++)
            {
               nr1 = [[MulleCppIntegerToken newWithObject:@( i)] autorelease];
               for( j = 0; j <= 1; j++)
               {
                  nr2    = [[MulleCppIntegerToken newWithObject:@( j)] autorelease];
                  tokens = @[ op1, nr1, op2, op3, nr2];
                  result = [tu evaluateIntegerExpression:[tokens objectEnumerator]];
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
