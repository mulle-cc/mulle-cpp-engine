#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTokenEnumerator   *rover;

   rover = [[MulleCppTokenEnumerator new] autorelease];
   [rover pushEnumerator:[[NSArray array] objectEnumerator]];
   [rover pushEnumerator:[[NSArray array] objectEnumerator]];
   [rover popEnumerator];
   [rover pushEnumerator:[[NSArray array] objectEnumerator]];

   return( 0);
}
