#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *s;
   struct lexer_rangearray   ranges;
   MulleCppTranslationUnit   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;
   struct lexer_token        *t;
   unsigned int              loops;
   char                      buf[ 256];
   size_t                    len;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:""
"#ifndef X\n"
"x\n"
"#else\n"
"y\n"
"#endif\n"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   [tu setDebug:YES];
   do
   {
      t   = [tu nextLexerToken];
      len = lexer_token_c_string_description( t, buf, sizeof( buf));
      printf( "%.*s\n", (int) len, buf);
   }
   while( ! lexer_token_is_eof( t));

   return( 0);
}