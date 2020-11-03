#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppToken             *nr1;
   MulleCppToken             *nr2;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   MulleCppToken             *op3;
   NSInteger                 result;
   NSArray                   *tokens;

   tu  = [MulleCppTranslationUnit object];

   op1 = [[MulleCppToken newWithOperatorOpcode:lexer_parenthesis_l] autorelease];
   op2 = [[MulleCppToken newWithOperatorOpcode:lexer_plus] autorelease];
   op3 = [[MulleCppToken newWithOperatorOpcode:lexer_parenthesis_r] autorelease];

   nr1    = [[MulleCppIntegerToken newWithObject:@( 1)] autorelease];
   nr2    = [[MulleCppIntegerToken newWithObject:@( 2)] autorelease];
   tokens = @[ op1, nr1, op2, nr2, op3 ];
   result = [tu evaluateIntegerExpression:[tokens objectEnumerator]];
   printf( "( 1 + 2 ) = %ld\n", (long) result);

   return( 0);
}
