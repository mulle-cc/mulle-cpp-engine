#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *s;
   struct lexer_rangearray   ranges;

   _lexer_rangearray_init( &ranges, 0, NULL);
   _lexer_rangearray_reset( &ranges);
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "VfL "));
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "Bochum "));
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "1848"));

   s = [[NSString newWithLexerRangeArray:&ranges
                               allocator:NULL] autorelease];
   printf( "Substring( 0, 15): %s\n", [[s substringWithRange:NSMakeRange( 0, 15)] UTF8String]);
   printf( "Substring( 0, 0): %s\n", [[s substringWithRange:NSMakeRange( 0, 0)] UTF8String]);
   printf( "Substring( 0, 4): %s\n", [[s substringWithRange:NSMakeRange( 0, 4)] UTF8String]);
   printf( "Substring( 1, 9): %s\n", [[s substringWithRange:NSMakeRange( 1, 9)] UTF8String]);
   printf( "Substring( 0, 15): %s\n", [[s substringWithRange:NSMakeRange( 0, 15)] UTF8String]);
   printf( "Substring( 11, 2): %s\n", [[s substringWithRange:NSMakeRange( 11, 2)] UTF8String]);

   _lexer_rangearray_done( &ranges);

   return( 0);
}