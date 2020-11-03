#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   NSInteger                 result;
   MulleCppToken             *nr;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   NSArray                   *tokens;

   tu       = [MulleCppTranslationUnit object];

   op1 = [[MulleCppToken newWithOperatorOpcode:lexer_parenthesis_l] autorelease];
   op2 = [[MulleCppToken newWithOperatorOpcode:lexer_parenthesis_r] autorelease];

   nr     = [[MulleCppIntegerToken newWithObject:@( 1)] autorelease];
   tokens = @[ op1, nr, op2];
   result = [tu evaluateIntegerExpression:[tokens objectEnumerator]];
   printf( "( 1 ) = %ld\n", (long) result);

   return( 0);
}
