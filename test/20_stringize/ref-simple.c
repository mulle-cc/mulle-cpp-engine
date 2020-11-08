#include <stdio.h>


#define FOO   foo
#define x( a)	# a



int   main( void)
{
   printf( "%s\n", x());
   printf( "%s\n", x( "VfL"));
   printf( "%s\n", x( "1848"));
   printf( "%s\n", x( Bochum));
   printf( "%s\n", x( FOO));
   printf( "%s\n", x( 1848));
   return( 0);
}
