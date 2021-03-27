#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile    *tu;
   MulleCppMacro   *macro;
   MulleCppToken   *token;
   MulleCpp        *cpp;
   NSEnumerator    *rover;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppSourceFile alloc] initWithCString:"#define X a\n"
"#define Y X + X\n"
"Y"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextTokenIgnoringWhitespaceAndComments])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
