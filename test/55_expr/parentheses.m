#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   NSInteger                 result;
   MulleCppToken             *nr;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   NSArray                   *tokens;

   tu       = [MulleCppFile object];

   op1 = [[MulleCppToken newWithTokenCode:lexer_parenthesis_l] autorelease];
   op2 = [[MulleCppToken newWithTokenCode:lexer_parenthesis_r] autorelease];

   nr     = [[MulleCppIntegerToken newWithObject:@( 1)] autorelease];
   tokens = @[ op1, nr, op2];
   result = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens];
   printf( "( 1 ) = %ld\n", (long) result);

   return( 0);
}
