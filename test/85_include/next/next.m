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
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   [tu checkIfStack];

   return( 0);
}
