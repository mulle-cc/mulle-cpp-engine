#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppSourceFile alloc] initWithCString:""
"#ifdef X garbage\n"
"x\n"
"#else\n"
"y\n"
"#endif\n"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   NSEnumerator    *rover;

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}