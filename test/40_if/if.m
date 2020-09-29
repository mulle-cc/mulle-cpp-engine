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
   unsigned int               loops;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:""
"#if 1\n"
"x"
"#else\n"
"y\n"
"#endif\n"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   do
   {
      t = [tu nextLexerToken];
   }
   while( ! lexer_token_is_eof( t));

   return( 0);
}