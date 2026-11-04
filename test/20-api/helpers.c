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


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_token     *token;
   const char                 *source;
   char                       buf[ 16];
   char                       trunc[ 16];
   size_t                     n;
   int                        rval;

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_c;

   cpp = mulle_cpp_create( config);

   source = "foo 42\n";
   mulle_cpp_push_source( cpp, "helpers", source, strlen( source));

   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      memset( trunc, 0, sizeof( trunc));
      n = mulle_cpp_token_get_bytes( token, trunc, 2);
      mulle_printf( "%-10s space=%d newline=%d identifier=%d length=%zu trunc2=%zu [%s]\n",
              kind_name( token->kind),
              mulle_cpp_token_is_space( token),
              mulle_cpp_token_is_newline( token),
              mulle_cpp_token_is_identifier( token),
              mulle_cpp_token_get_length( token),
              n, trunc);
   }

   /* NULL token: every helper must be safe */
   mulle_printf( "null space=%d newline=%d identifier=%d length=%zu\n",
           mulle_cpp_token_is_space( NULL),
           mulle_cpp_token_is_newline( NULL),
           mulle_cpp_token_is_identifier( NULL),
           mulle_cpp_token_get_length( NULL));

   /* get_bytes guards: NULL token, NULL buffer, zero max */
   n = mulle_cpp_token_get_bytes( NULL, buf, sizeof( buf));
   mulle_printf( "bytes_null_token=%zu\n", n);
   n = mulle_cpp_token_get_bytes( token, NULL, sizeof( buf));
   mulle_printf( "bytes_null_buffer=%zu\n", n);
   n = mulle_cpp_token_get_bytes( token, buf, 0);
   mulle_printf( "bytes_zero_max=%zu\n", n);

   mulle_cpp_destroy( cpp);
   return( 0);
}
