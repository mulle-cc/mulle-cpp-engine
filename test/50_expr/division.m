#import <MulleCPreprocessor/MulleCPreprocessor.h>


//
// all binary operators that evaluateIntegerExpression should evaluate for
// cpp
//
static lexer_opcode_t   binary_operators[] =
{
   lexer_percent,
   lexer_slash
};


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppToken             *token;
   NSInteger                 result;
   MulleCppToken             *nr1;
   MulleCppToken             *nr2;
   MulleCppToken             *op;
   NSInteger                 i;
   NSInteger                 j;
   lexer_opcode_t            *p;
   lexer_opcode_t            *sentinel;
   NSArray                   *tokens;

   tu       = [MulleCppTranslationUnit object];

   p        = binary_operators;
   sentinel = &p[ sizeof( binary_operators) / sizeof( *p)];

   while( p < sentinel)
   {
      op = [[MulleCppToken newWithOperatorOpcode:*p++] autorelease];

      for( i = 0; i <= 4; i++)
      {
         nr1 = [[MulleCppIntegerToken newWithObject:@( i)] autorelease];
         for( j = 1; j <= 2; j++)
         {
            nr2    = [[MulleCppIntegerToken newWithObject:@( j)] autorelease];
            tokens = @[ nr1, op, nr2];
            result = [tu evaluateIntegerExpression:[tokens objectEnumerator]];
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
