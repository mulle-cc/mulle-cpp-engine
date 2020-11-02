#import <MulleCPreprocessor/MulleCPreprocessor.h>


//
// all binary operators that evaluateIntegerExpression should evaluate for
// cpp
//
static lexer_opcode_t   unary_operators[] =
{
   lexer_minus,
   lexer_plus,
   lexer_exclamation,       // test separately
   lexer_tilde,
};


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppToken             *token;
   NSInteger                 result;
   MulleCppToken             *nr1;
   MulleCppToken             *op;
   NSInteger                 i;
   NSInteger                 j;
   lexer_opcode_t            *p;
   lexer_opcode_t            *sentinel;
   NSArray                   *tokens;

   tu       = [MulleCppTranslationUnit object];

   p        = unary_operators;
   sentinel = &p[ sizeof( unary_operators) / sizeof( *p)];

   while( p < sentinel)
   {
      op = [[MulleCppToken newWithOperatorOpcode:*p++] autorelease];

      for( i = 0; i <= 1; i++)
      {
         nr1 = [[MulleCppIntegerToken newWithObject:@( i)] autorelease];
         tokens = @[ op, nr1];
         result = [tu evaluateIntegerExpression:[tokens objectEnumerator]];
         printf( "%s %ld = %ld\n",
                        [[op description] UTF8String],
                        (long) i,
                        (long) result);
      }
   }

   return( 0);
}
