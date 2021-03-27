#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile    *tu;
   MulleCppToken   *nr1;
   MulleCppToken   *op1;
   MulleCppToken   *op2;
   MulleCppToken   *op3;
   NSInteger       result;
   NSArray         *tokens;

   tu  = [MulleCppFile object];

   op1 = [[MulleCppToken newWithTokenCode:lexer_parenthesis_l] autorelease];
   op2 = [[MulleCppToken newWithTokenCode:lexer_exclamation] autorelease];
   op3 = [[MulleCppToken newWithTokenCode:lexer_parenthesis_r] autorelease];

   nr1    = [[MulleCppIntegerToken newWithObject:@( 1)] autorelease];
   tokens = @[ op1, op2, nr1, op3 ];
   result = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens];
   printf( "( ! 1 ) = %ld\n", (long) result);

   return( 0);
}
