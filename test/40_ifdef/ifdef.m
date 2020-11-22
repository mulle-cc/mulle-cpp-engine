#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppFile alloc] initWithCString:""
"#ifdef X\n"
"x\n"
"#else\n"
"#define X\n"
"y\n"
"#endif\n"
"#ifdef X\n"
"x\n"
"#else\n"
"y\n"
"#endif\n"
   ] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}