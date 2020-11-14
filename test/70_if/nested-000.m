#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];

   // check for resolution of identifiers and proper precedence
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:""
"#if 0\n"
"1\n"
"# if 0\n"
"2\n"
"# else\n"
"3\n"
"# endif\n"
"#else\n"
"4\n"
"# if 0\n"
"5\n"
"# else\n"
"6\n"
"# endif\n"
"7\n"
"#endif\n"
   ] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
