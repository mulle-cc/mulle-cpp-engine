#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;
   lexer_opcode_t            opcode;
   lexer_opcode_t            prev_opcode;
   NSUInteger                line;
   NSUInteger                old_line;
   NSInteger                 diff;

   cpp = [MulleCpp object];

   // check for resolution of identifiers and proper precedence
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:""
"#define X   a \\\nb\n"
"an_identifier\n"
"100\n"
"1.00e-12\n"
"'1234'\n"
"// eol comment\n"
"\"a\\\nmultiline\\\nstring\"\n"
"\"string with \\\" quoted doublequotes\"\n"
"+\n"
"/* multiline\ncomment */\n"
"<<=\n"
"#line 100 \"foo\"\n"
"X\n"
] autorelease];
   [tu setCpp:cpp];
   [tu setFilename:@"<source>"];
   [tu setTokenizesWhitespaceAndComments:YES];
   [tu setDebug:YES];

   // emit [tu start]
   opcode = unknown;
   while( token = [tu nextObject])
   {
      prev_opcode = opcode;
      opcode      = [token opcode];
      switch( opcode)
      {
      case multiline_comment :
      case eol_comment :
         putchar( ' ');
         continue;
#if 0
      case line :
         if( prev_opcode != newline)
            putchar( '\n');
         printf( "# %ld\n", [token line]);
         break;

      case file :
         if( prev_opcode != newline)
            putchar( '\n');
         printf( "# %ld \"%s\"\n", [token line], [token file]);
         break;
#endif
      }
      [tu fprintf:stdout];
      [token fprintf:stdout];
   }
   // emit [tu end]

   return( 0);
}
