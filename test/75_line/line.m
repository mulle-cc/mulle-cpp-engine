#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppFile   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];

   // check for resolution of identifiers and proper precedence
   tu  = [[[MulleCppSourceFile alloc] initWithCString:""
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
   NSEnumerator    *rover;

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextTokenIgnoringWhitespaceAndComments])
      printf( "%s %ld: %s\n",
            [[tu filename] UTF8String],
            [[[rover lexerInfo] objectForKey:MulleCppLineKey] unsignedLongValue],
            [[token debugDescription] UTF8String]);

   return( 0);
}
