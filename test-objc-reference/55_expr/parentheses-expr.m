#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   MulleCppToken             *key1;
   MulleCppToken             *key2;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   MulleCppToken             *op3;
   NSInteger                 result;
   NSArray                   *tokens;

   tu  = [MulleCppFile object];

   op1 = [[MulleCppToken newWithTokenCode:lexer_parenthesis_l] autorelease];
   op2 = [[MulleCppToken newWithTokenCode:lexer_plus] autorelease];
   op3 = [[MulleCppToken newWithTokenCode:lexer_parenthesis_r] autorelease];

   key1   = [[MulleCppIdentifierToken newWithObject:@"X"] autorelease];
   key2   = [[MulleCppIdentifierToken newWithObject:@"Y"] autorelease];
   tokens = @[ op1, key1, op2, key2, op3 ];
   result = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens];
   printf( "( X + Y ) = %ld\n", (long) result);

   return( 0);
}
