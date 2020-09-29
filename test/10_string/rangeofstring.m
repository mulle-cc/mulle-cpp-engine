#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *s;
   struct lexer_rangearray   ranges;

   _lexer_rangearray_init( &ranges, 0, NULL);
   _lexer_rangearray_reset( &ranges);
   _lexer_rangearray_add( &ranges, lexer_range_make_cstring( "VfL "));
   _lexer_rangearray_add( &ranges, lexer_range_make_cstring( "Bochum "));
   _lexer_rangearray_add( &ranges, lexer_range_make_cstring( "1848"));

   s = [[NSString newWithLexerRangeArray:&ranges
                               allocator:NULL] autorelease];
   printf( "Range of string: %s\n", [NSStringFromRange( [s rangeOfString:@"um 18"]) UTF8String]);

   _lexer_rangearray_done( &ranges);
   return( 0);
}