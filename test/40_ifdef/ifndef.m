#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:""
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
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
