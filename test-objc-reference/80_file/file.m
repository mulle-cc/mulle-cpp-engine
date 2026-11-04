#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppSourceFile   *tu;
   MulleCppMacro        *macro;
   MulleCppToken        *token;
   MulleCpp             *cpp;

   cpp = [MulleCpp object];

   // check for resolution of identifiers and proper precedence
   tu = [MulleCppSourceFile objectWithPath:@"testfile.c"];
   [tu setCpp:cpp];

   // start lexing to build the definition
   NSEnumerator    *rover;

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextTokenIgnoringWhitespaceAndComments])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
