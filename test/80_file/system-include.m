#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile    *tu;
   MulleCppMacro   *macro;
   MulleCppToken   *token;
   MulleCpp        *cpp;

   cpp = [MulleCpp object];
   [cpp setTokenizesWhitespaceAndComments:NO];

   [cpp addToSystemIncludes:@"."];
   // check for resolution of identifiers and proper precedence
   tu = [cpp sourceFileNamed:@"system-source.c"];
   [tu setCpp:cpp];

   // start lexing to build the definition
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   [tu checkIfStack];

   return( 0);
}
