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
   config.dialect.kind = mulle_cpp_dialect_c;

   cpp = mulle_cpp_create( config);

   run( cpp, "if-true",
        "#if 1\nA\n#else\nB\n#endif\n");

   run( cpp, "if-false",
        "#if 0\nA\n#else\nB\n#endif\n");

   run( cpp, "elif",
        "#if 0\nA\n#elif 1\nB\n#else\nC\n#endif\n");

   run( cpp, "elif-chain",
        "#if 0\nA\n#elif 0\nB\n#elif 1\nC\n#else\nD\n#endif\n");

   run( cpp, "ifdef-defined",
        "#define FOO 1\n#ifdef FOO\nYES\n#endif\n");

   run( cpp, "ifdef-undefined",
        "#ifdef NOPE\nYES\n#else\nNO\n#endif\n");

   run( cpp, "ifndef",
        "#undef FOO\n#ifndef FOO\nUNDEFINED\n#else\nDEFINED\n#endif\n");

   run( cpp, "nested",
        "#if 1\n#if 0\nX\n#else\nY\n#endif\n#endif\n");

   run( cpp, "nested-outer-false",
        "#if 0\n#if 1\nX\n#endif\n#else\nOUTER\n#endif\n");

   run( cpp, "defined-op",
        "#define FOO 1\n#if defined(FOO) && !defined(BAR)\nOK\n#endif\n");

   run( cpp, "arithmetic",
        "#if (2 + 3 * 4) == 14\nMATH\n#endif\n");

   run( cpp, "macro-value",
        "#define N 5\n#if N > 3\nBIG\n#endif\n");

   run( cpp, "ternary",
        "#if 1 ? 2 : 0\nTERN\n#endif\n");

   /* an unbalanced replacement list is legal: the directive line closes it */
   run( cpp, "unbalanced-parens",
        "#define VAL ((  (4   ) )\n"
        "#if VAL) >= 4\n"
        "TAKEN\n"
        "#endif\n");

   /* a replacement list is spliced textually, it does not gain parentheses */
   run( cpp, "textual-replacement",
        "#define A 1 + 2\n"
        "#if A * 3 == 7\n"
        "SEVEN\n"
        "#endif\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
