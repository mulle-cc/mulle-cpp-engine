#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];

   // check for resolution of identifiers and proper precedence
   tu  = [[[MulleCppSourceFile alloc] initWithCString:""
"#if 0 ? 0 : 1 ? 1 : 0\n"
"x\n"
"#endif\n"
] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   NSEnumerator    *rover;

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextTokenIgnoringWhitespaceAndComments])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
