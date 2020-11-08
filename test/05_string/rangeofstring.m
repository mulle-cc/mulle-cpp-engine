#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *s;
   struct lexer_rangearray   ranges;
   NSRange                   found;

   _lexer_rangearray_init( &ranges, 0, NULL);
   _lexer_rangearray_reset( &ranges);
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "VfL "));
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "Bochum "));
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "1848"));
#if 1
   s = [[NSString newWithLexerRangeArray:&ranges
                               allocator:NULL] autorelease];
#else
   s     = @"VfL Bochum 1848";
#endif
   found = [s rangeOfString:@"um 18"];
   printf( "Range of string: %s\n", [NSStringFromRange( found) UTF8String]);

   _lexer_rangearray_done( &ranges);
   return( 0);
}