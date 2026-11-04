#include <stdio.h>


#define FOO   foo
#define x( a ...)	# a



int   main( void)
{
   printf( "%s\n", x());
   printf( "%s\n", x( FOO, "VfL"));
   printf( "%s\n", x( "VfL", 1848));
   printf( "%s\n", x( Bochum, 1848));
   printf( "%s\n", x( 1848, FOO));

   return( 0);
}
