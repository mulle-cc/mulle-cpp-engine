#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:"#define FOO( a, b) a+b\n"
"#define BAR( a, d)  FOO( d, a)\n"
"BAR(x, y - 2)"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
