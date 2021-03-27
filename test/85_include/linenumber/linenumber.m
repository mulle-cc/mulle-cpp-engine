#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSEnumerator    *rover;
   MulleCppFile    *tu;
   MulleCppMacro   *macro;
   MulleCppToken   *token;
   MulleCpp        *cpp;

   cpp = [MulleCpp object];

   tu = [cpp sourceFileNamed:@"source.c"];

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextTokenIgnoringWhitespaceAndComments])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
