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

   /* GLSL ES 1.00: __FILE__ is the #line source string number, an integer,
    * not the quoted source name (that is the C meaning) */
   run( cpp, "file",
        "__FILE__\n");

   run( cpp, "line",
        "a\nb\n__LINE__\n");

   /* #line source-string-number: __FILE__ is that decimal integer, and
    * __LINE__ still tracks the line number */
   run( cpp, "line-source-string",
        "#line 234 10\n__FILE__\n__LINE__\n");

   mulle_cpp_destroy( cpp);

   memset( &config, 0, sizeof( config));
   mulle_cpp_dialect_init( &config.dialect, mulle_cpp_dialect_c);
   cpp = mulle_cpp_create( config);

   run( cpp, "c-no-gl-es",
        "GL_ES\n");

   /* C keeps __FILE__ a quoted filename string */
   run( cpp, "file-c-string",
        "#line 234 \"foo\"\n__FILE__\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
