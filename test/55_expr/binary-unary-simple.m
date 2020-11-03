#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   NSInteger                 result;
   MulleCppToken             *nr1;
   MulleCppToken             *nr2;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   MulleCppToken             *op3;
   NSArray                   *tokens;

   tu = [MulleCppTranslationUnit object];

   // ! 1 - + 1 = 1

   op1 = [[MulleCppToken newWithOperatorOpcode:lexer_exclamation] autorelease];
   op2 = [[MulleCppToken newWithOperatorOpcode:lexer_minus] autorelease];
   op3 = [[MulleCppToken newWithOperatorOpcode:lexer_plus] autorelease];
   nr1 = [[MulleCppIntegerToken newWithObject:@1] autorelease];
   nr2 = [[MulleCppIntegerToken newWithObject:@1] autorelease];
   tokens = @[ op1, nr1, op2, op3, nr2];
   result = [tu evaluateIntegerExpression:[tokens objectEnumerator]];
   printf( "%s 1 %s %s 1 = %ld\n",
                  [[op1 description] UTF8String],
                  [[op2 description] UTF8String],
                  [[op3 description] UTF8String],
                  (long) result);

   return( 0);
}
