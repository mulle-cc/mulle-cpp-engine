#import <MulleCPreprocessor/MulleCPreprocessor.h>


//
// all binary operators that evaluateIntegerExpression should evaluate for
// cpp
//
static lexer_code_t   unary_operators[] =
{
   lexer_minus,
   lexer_plus,
   lexer_exclamation,       // test separately
   lexer_tilde,
};


int   main( int argc, char *argv[])
{
   lexer_code_t            *p;
   lexer_code_t            *sentinel;
   MulleCppToken             *nr1;
   MulleCppToken             *op;
   MulleCppFile   *tu;
   NSArray                   *tokens;
   NSInteger                 i;
   NSInteger                 j;
   NSInteger                 result;

   tu       = [MulleCppFile object];

   p        = unary_operators;
   sentinel = &p[ sizeof( unary_operators) / sizeof( *p)];

   while( p < sentinel)
   {
      op = [[MulleCppToken newWithTokenCode:*p++] autorelease];

      for( i = 0; i <= 1; i++)
      {
         nr1    = [[MulleCppIntegerToken newWithObject:@( i)] autorelease];
         tokens = @[ op, nr1];
         result = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens];
         printf( "%s %ld = %ld\n",
                        [[op description] UTF8String],
                        (long) i,
                        (long) result);
      }
   }

   return( 0);
}
