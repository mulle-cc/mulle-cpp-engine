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
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:"#define FOO a+b\n"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   do
   {
      t = [tu nextLexerToken];
   }
   while( ! lexer_token_is_eof( t));

   // always an array, if count == 0 definition is empty
   macro = [cpp macroForKey:@"FOO"];
   for( token in [macro tokens])
   {
      printf( "%s\n", [[token debugDescription] UTF8String]);
   }
   return( 0);
}