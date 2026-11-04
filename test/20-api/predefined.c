#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <stdio.h>
#include <string.h>


static void   run( struct mulle_cpp *cpp, const char *label, const char *text)
{
   struct mulle_cpp_token   *token;
   char                     buf[ 64];
   size_t                   n;
   int                      rval;

   printf( "--- %s ---\n", label);
   mulle_cpp_push_source( cpp, label, text, strlen( text));
   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      n = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n] = 0;
      if( token->kind == mulle_cpp_token_newline)
         printf( "NL\n");
      else
         if( token->kind != mulle_cpp_token_whitespace)
            printf( "[%s]\n", buf);
   }
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;

   memset( &config, 0, sizeof( config));
   mulle_cpp_dialect_init( &config.dialect, mulle_cpp_dialect_glsl_es_100);
   cpp = mulle_cpp_create( config);

   run( cpp, "gl-es",
        "GL_ES\n");

   run( cpp, "version-macro",
        "__VERSION__\n");

   run( cpp, "file",
        "__FILE__\n");

   run( cpp, "line",
        "a\nb\n__LINE__\n");

   mulle_cpp_destroy( cpp);

   memset( &config, 0, sizeof( config));
   mulle_cpp_dialect_init( &config.dialect, mulle_cpp_dialect_c);
   cpp = mulle_cpp_create( config);

   run( cpp, "c-no-gl-es",
        "GL_ES\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
