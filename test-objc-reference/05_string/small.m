#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *s;
   struct lexer_rangearray   ranges;

   _lexer_rangearray_init( &ranges, 0, NULL);
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "abc"));
   s = [[NSString newWithLexerRangeArray:&ranges
                               allocator:NULL] autorelease];
   printf( "length: %ld  UTF8: \"%s\"",
            (long) [s length], (char *) [s UTF8String]);
   _lexer_rangearray_done( &ranges);
   return( 0);
}