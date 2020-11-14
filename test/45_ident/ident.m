#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:"#ident \"FOO\"\n"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n",
            [[token debugDescription] UTF8String]);

   return( 0);
}
