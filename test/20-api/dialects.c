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


/* the error verdict must be the engine's: no diagnostic callback, no
 * frontend, still a reliable answer */
static void   verdict( enum mulle_cpp_dialect_kind kind, const char *label,
                       const char *text, int expect)
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_token     *token;

   memset( &config, 0, sizeof( config));
   mulle_cpp_dialect_init( &config.dialect, kind);
   /* no diagnostic callback on purpose */
   cpp = mulle_cpp_create( config);
   mulle_cpp_push_source( cpp, label, text, strlen( text));
   while( mulle_cpp_next_token( cpp, &token) == mulle_cpp_ok)
      ;

   mulle_printf( "%s: %s\n", label,
                 mulle_cpp_has_error( cpp) == expect ? "ok" : "FAIL");
   mulle_cpp_destroy( cpp);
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

   run( cpp, "caret-caret",
        "a ^^ b\n");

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
   verdict( mulle_cpp_dialect_c, "c-error",
            "#error boom\n", 1);
   verdict( mulle_cpp_dialect_c, "c-warning",
            "#warning careful\n", 0);
   verdict( mulle_cpp_dialect_glsl_es_100, "glsl-include",
            "#include \"not-there.glsl\"\n", 1);
   verdict( mulle_cpp_dialect_glsl_es_100_strict, "strict-clean",
            "#version 100\n#define A 1\nA\n", 0);

   test( mulle_cpp_dialect_c, "C");
   test( mulle_cpp_dialect_glsl_es_100, "GLSL ES 1.00");
   test( mulle_cpp_dialect_glsl_es_100_strict, "GLSL ES 1.00 strict");

   return( 0);
}
