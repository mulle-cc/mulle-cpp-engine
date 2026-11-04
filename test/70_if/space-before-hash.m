#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];

   // directives may be preceded by whitespace before the '#'
   tu  = [[[MulleCppSourceFile alloc] initWithCString:""
"  #define X 1\n"
"\t#if defined( X)\n"
"   x\n"
"  #endif\n"
"   #if defined( Y)\n"
"   y\n"
"  #endif\n"
] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   NSEnumerator    *rover;

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
