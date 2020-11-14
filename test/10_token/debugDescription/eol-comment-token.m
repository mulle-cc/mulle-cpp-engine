#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppToken             *token;
   struct lexer_token        t;

   _lexer_rangearray_init( &t.ranges, 0, NULL);
   _lexer_rangearray_add( &t.ranges, _lexer_range_make_cstring( "// hello\n"));

   t.opcode  = lexer_eol_comment;
   token     = [MulleCppToken newWithLexerToken:&t];
   printf( "%s\n", [[token debugDescription] UTF8String]);
   [token release];

   _lexer_rangearray_done( &t.ranges);

   return( 0);
}