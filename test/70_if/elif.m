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
"#define Y 1\n"
"#if defined( X)\n"
"x\n"
"#elif defined( Y)\n"
"y\n"
"#else\n"
"z\n"
"#endif\n"
] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
