#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile    *tu;
   MulleCppMacro   *macro;
   MulleCppToken   *token;
   MulleCpp        *cpp;
   NSEnumerator    *rover;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppSourceFile alloc] initWithCString:""
"#ifndef X\n"
"x\n"
"#define X\n"
"#else\n"
"y\n"
"#endif\n"
"#ifndef X\n"
"x\n"
"#else\n"
"y\n"
"#endif\n"
	] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextTokenIgnoringWhitespaceAndComments])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
