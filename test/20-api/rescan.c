#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


static void   feed( struct mulle_cpp *cpp, const char *label, const char *text)
{
   struct mulle_cpp_token   *token;
   int                      rval;

   mulle_cpp_push_source( cpp, label, text, strlen( text));
   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
      ;
}


static void   run( struct mulle_cpp *cpp, const char *label, const char *text)
{
   struct mulle_cpp_token   *token;
   char                     buf[ 256];
   size_t                   n;
   int                      rval;

   mulle_printf( "--- %s ---\n", label);
   mulle_cpp_push_source( cpp, label, text, strlen( text));
   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      if( token->kind == mulle_cpp_token_newline)
      {
         mulle_printf( "NL\n");
         continue;
      }
      n = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n] = 0;
      mulle_printf( "[%s]", buf);
   }
   mulle_printf( "\n");
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_c;

   cpp = mulle_cpp_create( config);

   /* the exact macro set of the Kefir preprocessor_nested_replacement1 corpus
    * case: it exercises rescanning across an expansion boundary (STR3, STR5)
    * and keeping a macro disabled while it replaces itself (STR6, STR7) */
   feed( cpp, "definitions",
         "#define f(a) a *g\n"
         "#define g(a) f(a)\n"
         "#define CAT2(a, b) a##b\n"
         "#define CAT(a, b) CAT2(a, b)\n"
         "#define AB(o) CAT(o, y)\n"
         "#define TEST_X(x) ((void *) x)\n"
         "#define VAL TEST_X(VAL)\n"
         "#define TEST_Y(x) TEST_Y(x)\n"
         "#define _STR(s) #s\n"
         "#define STR(s) _STR(s)\n"
         "\n");

   run( cpp, "STR3", "STR(f(2)(9))\n");
   run( cpp, "STR5", "STR(CAT(A, B)(x))\n");
   run( cpp, "STR6", "STR(VAL)\n");
   run( cpp, "STR7", "STR(TEST_Y(VAL))\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
