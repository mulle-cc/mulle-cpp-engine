#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *s;
   struct lexer_rangearray   ranges;

   _lexer_rangearray_init( &ranges, 0, NULL);
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "VfL "));
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "Bochum "));
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "1848"));

   s = [[NSString newWithLexerRangeArray:&ranges
                               allocator:NULL] autorelease];
   if( ! [s isEqualToString:@"VfL Bochum 1848"])
   {
      fprintf( stderr, "isEqual mismatch\n");
      return( 1);
   }
   if( [s hash] != [@"VfL Bochum 1848" hash])
   {
      fprintf( stderr, "hash mismatch\n");
      return( 1);
   }

   _lexer_rangearray_done( &ranges);
   return( 0);
}