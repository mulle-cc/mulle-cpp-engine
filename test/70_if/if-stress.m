#import <MulleCPreprocessor/MulleCPreprocessor.h>


#define DEPTH  3


static void   create_if_then_else( struct mulle_buffer *buffer, int *kind, int level)
{
   switch( kind[ level] & 0x3)
   {
   case 0 : mulle_buffer_add_string( buffer, "#if 0\n"); break;
   case 1 : mulle_buffer_add_string( buffer, "#if 1\n"); break;
   case 2 : mulle_buffer_add_string( buffer, "#ifdef X\n"); break;
   case 3 : mulle_buffer_add_string( buffer, "#ifndef X\n"); break;
   }
   if( level < DEPTH - 1)
      create_if_then_else( buffer, kind, level + 1);

   switch( (kind[ level] >> 3) & 0x3)
   {
   case 0 : mulle_buffer_add_string( buffer, "#endif\n"); return;
   case 1 : mulle_buffer_add_string( buffer, "#else\n"); break;
   case 2 : mulle_buffer_add_string( buffer, "#elif 0\n"); break;
   case 3 : mulle_buffer_add_string( buffer, "#elif 1\n"); break;
   }

   if( level < DEPTH - 1)
      create_if_then_else( buffer, kind, level + 1);

   switch( (kind[ level] >> 6) & 0x3)
   {
   case 0 : mulle_buffer_add_string( buffer, "#endif\n"); return;
   case 1 : mulle_buffer_add_string( buffer, "#else\n"); break;
   case 2 : mulle_buffer_add_string( buffer, "#elif 0\n"); break;
   case 3 : mulle_buffer_add_string( buffer, "#elif 1\n"); break;
   }

   if( level < DEPTH - 1)
      create_if_then_else( buffer, kind, level + 1);

   mulle_buffer_add_string( buffer, "#endif\n");
}


//
// if stress, creates #if/#ifdef/ifndef #else #elif #endif
// this is to check, that nesting works properly
//
int   main( int argc, char *argv[])
{
   MulleCpp                  *cpp;
   MulleCppFile   *tu;
   MulleCppToken             *token;
   struct mulle_buffer       buffer;
   int                       level;
   int                       kind[ DEPTH];
   long                      loops;

   mulle_buffer_init( &buffer, 0, NULL);
   memset( kind, 0, sizeof( kind));


   for( loops = 1;; ++loops)
   {
      mulle_buffer_reset( &buffer);

      create_if_then_else( &buffer, kind, 0);
      mulle_buffer_add_byte( &buffer, 0);

      @autoreleasepool
      {
         cpp = [MulleCpp object];

         // check for resolution of identifiers and proper precedence
         tu  = [[[MulleCppSourceFile alloc] initWithCString:mulle_buffer_get_bytes( &buffer)] autorelease];
         [tu setCpp:cpp];

         @try
         {
            // just dry up tu
            NSEnumerator    *rover;

            rover = [tu tokenEnumerator];
            // start lexing to build the definition
            while( token = [rover nextObject]);
         }
         @catch( NSException *localException)
         {
            fprintf( stderr, "%s: %s\n",
                              [[localException description] UTF8String],
                              mulle_buffer_get_bytes( &buffer));
            abort();
         }
      }

      level = 0;
      while( ++kind[ level] > 0x3F)
      {
         fprintf( stderr, "%ld loops executed\n", loops);
         kind[ level] = 0x0;
         if( ++level >= DEPTH)
         {
            mulle_buffer_done( &buffer);
            return( 0);
         }
      }
   }
   return( 0);
}
