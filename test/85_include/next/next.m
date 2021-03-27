#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile    *tu;
   MulleCppMacro   *macro;
   MulleCppToken   *token;
   MulleCpp        *cpp;

   cpp = [MulleCpp object];

   // check for resolution of identifiers and proper precedence
   [cpp addToSystemIncludes:@"system/include"];
   [cpp addToSystemIncludes:@"system2/include"];
   tu = [cpp sourceFileNamed:@"source.c"];

   // start lexing to build the definition
   NSEnumerator    *rover;

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
