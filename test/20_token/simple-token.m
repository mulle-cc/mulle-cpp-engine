#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppToken             *token;
   struct lexer_token        t;

   _lexer_rangearray_init( &t.ranges, 0, NULL);

   t.opcode = lexer_gt_gt_eq;
   t.line   = 1000;

   token    = [MulleCppToken newWithLexerToken:&t];
   printf( "token: %s\n", [[token debugDescription] UTF8String]);
   [token release];

   _lexer_rangearray_done( &t.ranges);

   return( 0);
}
