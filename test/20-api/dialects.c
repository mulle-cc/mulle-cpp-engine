#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


static void   run( struct mulle_cpp *cpp, const char *label, const char *text)
{
   struct mulle_cpp_token   *token;
   char                     buf[ 64];
   size_t                   n;
   int                      rval;

   mulle_printf( "--- %s ---\n", label);
   mulle_cpp_push_source( cpp, label, text, strlen( text));
   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      n = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n] = 0;
      if( token->kind == mulle_cpp_token_newline)
         mulle_printf( "NL\n");
      else
         if( token->kind != mulle_cpp_token_whitespace)
            mulle_printf( "[%s]\n", buf);
   }
}


static void   test( enum mulle_cpp_dialect_kind kind, const char *name)
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;

   memset( &config, 0, sizeof( config));
   mulle_cpp_dialect_init( &config.dialect, kind);
   cpp = mulle_cpp_create( config);

   mulle_printf( "=== %s ===\n", name);

   run( cpp, "version",
        "#version 100\nA\n");

   run( cpp, "extension",
        "#extension GL_OES_standard_derivatives : enable\nB\n");

   run( cpp, "hash-op",
        "#define STR(x) #x\nSTR(hi)\n");

   run( cpp, "paste-op",
        "#define CAT(a,b) a ## b\nCAT(foo,bar)\n");

   mulle_cpp_destroy( cpp);
}


int   main( int argc, char *argv[])
{
   test( mulle_cpp_dialect_c, "C");
   test( mulle_cpp_dialect_glsl_es_100, "GLSL ES 1.00");
   test( mulle_cpp_dialect_glsl_es_100_strict, "GLSL ES 1.00 strict");

   return( 0);
}
