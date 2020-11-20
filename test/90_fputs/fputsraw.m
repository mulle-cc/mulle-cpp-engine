#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;

   cpp = [MulleCpp object];
   [cpp setTokenizesWhitespaceAndComments:YES];

   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:""
"#define X   a \\\nb\n"
"an_identifier\n"
"an_identifier\\\nwith\\\n\\\ncontinuations\n"
"100\n"
"1.00\\\ne-12\n"
"'1234'\n"
"   indented\n"
"// eol comment\n"
"\"a\\\nmultiline\\\nstring\"\n"
"\"string with \\\" quoted doublequotes\"\n"
"+\n"
"/* multiline\ncomment */\n"
"<<=\n"
"|\\\n|\n"
"#line 100 \"foo\"\n"
"X\n"
] autorelease];
   [tu setCpp:cpp];
   [tu setFilename:@"<source>"];
   [tu setDebugLexer:YES];
   [tu setTokenizesWhitespaceAndComments:YES];

   //
   // check that fprintf produces text like the original
   //
   while( token = [tu nextObject])
   {
      // fprintf( stdout, "<%s ", [[token class] cStringDescription]);
      [token fputsRaw:stdout];
      // fprintf( stdout, ">");
   }
   // emit [tu end]

   return( 0);
}
