#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   NSString                  *s;
   struct lexer_rangearray   ranges;

   _lexer_rangearray_init( &ranges, 0, NULL);

   s = [[NSString newWithLexerRangeArray:&ranges
                               allocator:NULL] autorelease];
   printf( "length: %ld  UTF8: \"%s\"\n",
            (long) [s length], (char *) [s UTF8String]);
   _lexer_rangearray_done( &ranges);
   return( 0);
}