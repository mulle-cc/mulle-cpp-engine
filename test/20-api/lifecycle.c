#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


static char   *kind_name( enum mulle_cpp_token_kind kind)
{
   switch( kind)
   {
   case mulle_cpp_token_whitespace : return( "whitespace");
   case mulle_cpp_token_newline    : return( "newline");
   case mulle_cpp_token_identifier : return( "identifier");
   case mulle_cpp_token_number     : return( "number");
   case mulle_cpp_token_string     : return( "string");
   case mulle_cpp_token_characters : return( "characters");
   case mulle_cpp_token_operator   : return( "operator");
   case mulle_cpp_token_directive  : return( "directive");
   case mulle_cpp_token_eof        : return( "eof");
   default                         : return( "unknown");
   }
}


static void   drain( struct mulle_cpp *cpp)
{
   struct mulle_cpp_token   *token;
   char                     buf[ 64];
   size_t                   n;
   int                      rval;

   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      n       = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n] = 0;
      mulle_printf( "%-10s [%s]\n", kind_name( token->kind), buf);
   }
   mulle_printf( "end rval=%d\n", rval);
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_token     *token;
   void                       *p;

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_c;

   /* zero alignment falls back to the natural pointer alignment */
   cpp = mulle_cpp_create( config);

   mulle_printf( "arena=%s\n", mulle_cpp_get_arena( cpp) ? "yes" : "no");
   mulle_printf( "arena_null=%s\n", mulle_cpp_get_arena( NULL) ? "yes" : "no");

   p = mulle_cpp_alloc( cpp, 8, 0);
   mulle_printf( "alloc=%s\n", p ? "yes" : "no");
   /* zero size and NULL cpp are terminal programmer errors now (fail vector),
    * so they are intentionally not exercised here. */

   mulle_printf( "push_null_cpp=%d\n",
           mulle_cpp_push_source( NULL, "x", "y", 1));
   mulle_printf( "push_null_bytes=%d\n",
           mulle_cpp_push_source( cpp, "x", NULL, 1));
   mulle_printf( "pop_empty=%d\n", mulle_cpp_pop_source( cpp));

   mulle_printf( "next_null_cpp=%d\n", mulle_cpp_next_token( NULL, &token));
   mulle_printf( "next_null_token=%d\n", mulle_cpp_next_token( cpp, NULL));
   mulle_printf( "next_need_input=%d\n", mulle_cpp_next_token( cpp, &token));

   /* nested sources: inner is consumed first, then the outer */
   mulle_cpp_push_source( cpp, "outer", "outer\n", 6);
   mulle_cpp_push_source( cpp, "inner", "inner\n", 6);
   drain( cpp);

   /* destroy with a still-populated source stack must not leak */
   mulle_cpp_push_source( cpp, "a", "a", 1);
   mulle_cpp_push_source( cpp, "b", "b", 1);
   mulle_cpp_destroy( cpp);

   mulle_cpp_destroy( NULL);
   return( 0);
}
