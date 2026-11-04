#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


static void   run( struct mulle_cpp *cpp, const char *label, const char *text)
{
   struct mulle_cpp_token   *token;
   char                     buf[ 128];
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

   run( cpp, "object", "#define FOO bar\nFOO\n");
   run( cpp, "object-number", "#define N 42\nN\n");
   run( cpp, "function", "#define ADD(a,b) a + b\nADD(1,2)\n");
   run( cpp, "nested", "#define A B\n#define B C\nA\n");
   run( cpp, "recursion", "#define X X\nX\n");
   run( cpp, "stringize", "#define STR(x) #x\nSTR(hi)\n");
   run( cpp, "paste", "#define CAT(a,b) a##b\nCAT(foo,bar)\n");
   run( cpp, "variadic", "#define LOG(fmt,...) fmt\nLOG(a,b,c)\n");
   run( cpp, "space-call", "#define F(x) x\nF (1)\n");
   run( cpp, "arg-rescan", "#define ONE 1\n#define ADD(a,b) a+b\nADD(ONE,2)\n");
   run( cpp, "not-called", "#define F(x) x\nF + 1\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
