#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <stdio.h>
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


int   main( int argc, char *argv[])
{
   struct mulle_cpp_arena     *arena;
   struct mulle_cpp           *cpp;
   struct mulle_cpp_callbacks callbacks = { 0};
   struct mulle_cpp_dialect   dialect;
   struct mulle_cpp_token     *token;
   const char                 *source;
   char                       buf[ 256];
   int                        rval;

   memset( &dialect, 0, sizeof( dialect));
   dialect.kind = mulle_cpp_dialect_c;

   arena = mulle_cpp_arena_create( 0);
   cpp   = mulle_cpp_create( dialect, arena, callbacks);

   source = "foo bar 42\n";
   mulle_cpp_push_source( cpp, "smoke", source, strlen( source));

   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      size_t   n;

      n        = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n]  = 0;
      printf( "%-10s [%s]\n", kind_name( token->kind), buf);
   }
   printf( "eof\n");

   mulle_cpp_destroy( cpp);
   mulle_cpp_arena_destroy( arena);
   return( 0);
}
