#include <stdio.h>


#define FOO       "foo"
#define x( a, b)	a ## b

#define stringize( a)   #a


/*
   1848
   foo
   18481848
   2
*/
int   main( void)
{
   int   Bochum1848 = 1848;

   printf( "%d\n", x( Bochum, 1848));
   printf( "%s\n", x( F, OO));
   printf( "%ld\n",  (long) x( 1848, 1848));
   printf( "%d\n", 1 x( <, =) 1);

   return( 0);
}
