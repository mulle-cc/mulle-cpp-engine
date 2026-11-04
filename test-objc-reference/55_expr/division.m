#import <MulleCPreprocessor/MulleCPreprocessor.h>


//
// all binary operators that evaluateIntegerExpression should evaluate for
// cpp
//
static lexer_code_t   binary_operators[] =
{
   lexer_percent,
   lexer_slash
};


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   MulleCppToken             *token;
   NSInteger                 result;
   MulleCppToken             *nr1;
   MulleCppToken             *nr2;
   MulleCppToken             *op;
   NSInteger                 i;
   NSInteger                 j;
   lexer_code_t            *p;
   lexer_code_t            *sentinel;
   NSArray                   *tokens;

   tu       = [MulleCppFile object];

   p        = binary_operators;
   sentinel = &p[ sizeof( binary_operators) / sizeof( *p)];

   while( p < sentinel)
   {
      op = [[MulleCppToken newWithTokenCode:*p++] autorelease];

      for( i = 0; i <= 4; i++)
      {
         nr1 = [[MulleCppIntegerToken newWithObject:@( i)] autorelease];
         for( j = 1; j <= 2; j++)
         {
            nr2    = [[MulleCppIntegerToken newWithObject:@( j)] autorelease];
            tokens = @[ nr1, op, nr2];
            result = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens];
            printf( "%ld %s %ld = %ld\n",
                           (long) i,
                           [[op description] UTF8String],
                           (long) j,
                           (long) result);
         }
      }
   }

   return( 0);
}
