#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppFile alloc] initWithCString:"#define FOO( a, b) a+b\n"
"#define BAR( a, d)  FOO( d, a)\n"
"BAR(x, y - 2)"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
