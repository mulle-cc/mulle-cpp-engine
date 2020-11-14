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
"#define X 10\n"
"a\n"
"#line 100\n"
"x\n"
"#line X\n"
"y\n"
"#line 50 \"foo\"\n"
"z\n"
] autorelease];
   [tu setCpp:cpp];
   [tu setFilename:@"<source>"];

   // start lexing to build the definition
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s %ld: %s\n",
            [[tu filename] UTF8String],
            [tu line],
            [[token debugDescription] UTF8String]);

   return( 0);
}
