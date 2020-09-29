#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppToken             *token;
   struct lexer_token        t;

   memset( &t, 0, sizeof( t));
   t.opcode = lexer_star;
   t.line   = 1000;
   token    = [MulleCppToken newWithLexerToken:&t];
   [token release];

   return( 0);
}