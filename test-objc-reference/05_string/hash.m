#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *s;
   struct lexer_rangearray   ranges;
   NSUInteger                hash;
   NSUInteger                hash2;

   _lexer_rangearray_init( &ranges, 0, NULL);
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "VfL "));

   s = [[NSString newWithLexerRangeArray:&ranges
                               allocator:NULL] autorelease];
   hash  = [s hash];
   hash2 = [@"VfL " hash];
   if( hash != hash2)
      return( 1);

   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "Bochum "));
   _lexer_rangearray_add( &ranges, _lexer_range_make_cstring( "1848"));

   s = [[NSString newWithLexerRangeArray:&ranges
                               allocator:NULL] autorelease];
   hash = [s hash];
   hash2 = [@"VfL Bochum 1848" hash];
   if( hash != hash2)
      return( 1);

   _lexer_rangearray_done( &ranges);

   return( 0);
}