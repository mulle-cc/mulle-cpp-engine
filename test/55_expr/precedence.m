#import <MulleCPreprocessor/MulleCPreprocessor.h>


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
   MulleCppToken             *token;
   NSInteger                 result;
   MulleCppToken             *nr1;
   MulleCppToken             *nr2;
   MulleCppToken             *nr3;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   NSInteger                 i;
   NSInteger                 j;
   NSInteger                 k;
   lexer_opcode_t            *p;
   lexer_opcode_t            *q;
   lexer_opcode_t            *sentinel;
   NSArray                   *tokens;

   tu       = [MulleCppTranslationUnit object];

   p        = binary_operators;
   sentinel = &p[ sizeof( binary_operators) / sizeof( *p)];

   while( p < sentinel)
   {
      op1 = [[MulleCppToken newWithOperatorOpcode:*p++] autorelease];

      q   = binary_operators;
      while( q < sentinel)
      {
         op2 = [[MulleCppToken newWithOperatorOpcode:*q++] autorelease];
         for( i = -1; i <= 1; i++)
         {
            nr1 = [[MulleCppIntegerToken newWithObject:@( i)] autorelease];
            for( j = -1; j <= 1; j++)
            {
               nr2 = [[MulleCppIntegerToken newWithObject:@( j)] autorelease];
               for( k = -1; k <= 1; k++)
               {
                  nr3    = [[MulleCppIntegerToken newWithObject:@( k)] autorelease];
                  tokens = @[ nr1, op1, nr2, op2, nr3 ];
                  result = [tu evaluateIntegerExpression:[tokens objectEnumerator]];
                  printf( "%ld %s %ld %s %ld = %ld\n",
                                 (long) i,
                                 [[op1 description] UTF8String],
                                 (long) j,
                                 [[op2 description] UTF8String],
                                 (long) k,
                                 (long) result);
               }
            }
         }
      }
   }

   return( 0);
}
