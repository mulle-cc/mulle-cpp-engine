#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   NSInteger                 result;
   MulleCppToken             *nr1;
   MulleCppToken             *nr2;
   MulleCppToken             *nr3;
   MulleCppToken             *op1;
   MulleCppToken             *op2;
   NSInteger                 i;
   NSInteger                 j;
   NSArray                   *tokens;

   tu       = [MulleCppFile object];

   op1 = [[MulleCppToken newWithTokenCode:lexer_questionmark] autorelease];
   op2 = [[MulleCppToken newWithTokenCode:lexer_colon] autorelease];

   for( i = 0; i <= 1; i++)
   {
      nr1 = [[MulleCppIntegerToken newWithObject:@( i)] autorelease];
      nr2 = [[MulleCppIntegerToken newWithObject:@2] autorelease];
      nr3 = [[MulleCppIntegerToken newWithObject:@3] autorelease];

      tokens = @[ nr1, op1, nr2, op2, nr3 ];
      result = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens];
      printf( "%ld %s 2 %s 3 = %ld\n",
                     (long) i,
                     [[op1 description] UTF8String],
                     [[op2 description] UTF8String],
                     (long) result);
   }

   return( 0);
}
