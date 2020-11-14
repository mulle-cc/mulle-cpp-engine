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
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   [tu checkIfStack];

   return( 0);
}
