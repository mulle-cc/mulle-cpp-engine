#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTokenEnumerator   *rover;


#ifdef __MULLE_OBJC__
   // check that no classes are "stuck"
   if( mulle_objc_global_check_universe( __MULLE_OBJC_UNIVERSENAME__) !=
         mulle_objc_universe_is_ok)
      _exit( 1);
#endif

   rover = [[MulleCppTokenEnumerator new] autorelease];
   [rover pushEnumerator:[[NSArray array] objectEnumerator]];
   [rover pushEnumerator:[[NSArray array] objectEnumerator]];
   [rover popEnumerator];
   [rover pushEnumerator:[[NSArray array] objectEnumerator]];

   return( 0);
}
