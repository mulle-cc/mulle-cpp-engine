#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *parameter;
   MulleCppTranslationUnit   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;
   struct lexer_token        *t;

   cpp = [MulleCpp object];
   // add a little spice with continuation
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:"#define FOO(a,b) a\\\n+b\n"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   do
   {
      t = [tu nextLexerToken];
   }
   while( ! lexer_token_is_eof( t));

   // always an array, if count == 0 definition is empty
   macro = [cpp macroForKey:@"FOO"];
   printf( "parameters:\n");
   for( parameter in [macro parameters])
   {
      printf( "%s\n", [parameter UTF8String]);
   }
   printf( "tokens:\n");
   for( token in [macro tokens])
   {
      printf( "%s\n", [[token debugDescription] UTF8String]);
   }
   return( 0);
}