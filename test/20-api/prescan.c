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


/* Count how often `needle` is produced. Used for the deep REPEAT128 case,
 * whose expansion is 128 similar declarations: counting them keeps the golden
 * output small while still proving every invocation expanded. */
static void   count( struct mulle_cpp *cpp, const char *label, const char *text,
                     const char *needle)
{
   struct mulle_cpp_token   *token;
   char                     buf[ 256];
   size_t                   n;
   size_t                   found;
   int                      rval;

   found = 0;
   mulle_printf( "--- %s ---\n", label);
   mulle_cpp_push_source( cpp, label, text, strlen( text));
   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      if( token->kind == mulle_cpp_token_newline)
         continue;
      n = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n] = 0;
      if( ! strcmp( buf, needle))
         found++;
   }
   mulle_printf( "%zu\n", found);
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_c;

   cpp = mulle_cpp_create( config);

   /* Argument prescan must collect exactly the argument tokens. A lone
    * function-like macro name that is not followed by '(' must stay
    * unexpanded, but the argument-prescan sentinel frame must remain a hard
    * boundary: invocation lookahead must not retire it and leak the token
    * after the invocation into the argument (the copy1 / REPEAT128 bug). */
   feed( cpp, "definitions",
         "#define R1(f) f(0)\n"
         "#define R2(f) R1(f) R1(f)\n"
         "#define R4(f) R2(f) R2(f)\n"
         "#define TEST(x) struct S##x { int v; };\n"
         "#define TEST_HELPER(_count) struct buf_##_count { int v; };\n"
         "#define TESTN(_count) TEST_HELPER(_count)\n"
         "#define REPEAT1(_fn) _fn(__COUNTER__)\n"
         "#define REPEAT2(_fn) REPEAT1(_fn) REPEAT1(_fn)\n"
         "#define REPEAT4(_fn) REPEAT2(_fn) REPEAT2(_fn)\n"
         "#define REPEAT8(_fn) REPEAT4(_fn) REPEAT4(_fn)\n"
         "#define REPEAT16(_fn) REPEAT8(_fn) REPEAT8(_fn)\n"
         "#define REPEAT32(_fn) REPEAT16(_fn) REPEAT16(_fn)\n"
         "#define REPEAT64(_fn) REPEAT32(_fn) REPEAT32(_fn)\n"
         "#define REPEAT128(_fn) REPEAT64(_fn) REPEAT64(_fn)\n"
         "#define _STR(s) #s\n"
         "#define STR(s) _STR(s)\n"
         "\n");

   run( cpp, "R1", "STR(R1(TEST))\n");
   run( cpp, "R2", "STR(R2(TEST))\n");
   run( cpp, "R4", "STR(R4(TEST))\n");
   run( cpp, "REPEAT4", "STR(REPEAT4(TESTN))\n");

   /* the exact construct at the end of Kefir's copy1/definitions.h */
   count( cpp, "REPEAT128", "REPEAT128(TESTN)\n", "struct");

   mulle_cpp_destroy( cpp);
   return( 0);
}
