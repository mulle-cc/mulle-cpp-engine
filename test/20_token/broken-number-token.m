#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppToken             *token;
   struct lexer_token        t;

   _lexer_rangearray_init( &t.ranges, 0, NULL);
   _lexer_rangearray_add( &t.ranges, lexer_range_make_cstring( "18.48xe+20"));

   t.opcode = number;
   t.line   = 1000;

   token    = [MulleCppToken newWithLexerToken:&t];
   printf( "%s token: %s\n",
            [NSStringFromClass( [token class]) UTF8String],
            [[token debugDescription] UTF8String]);
   [token release];

   _lexer_rangearray_done( &t.ranges);

   return( 0);
}
