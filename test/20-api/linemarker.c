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
            mulle_printf( "[%s]@%lu\n", buf, (unsigned long) token->line);
   }
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_c;

   cpp = mulle_cpp_create( config);

   run( cpp, "plain",
        "A\nB\nC\n");

   run( cpp, "line-number",
        "A\n#line 100\nB\nC\n");

   run( cpp, "line-file",
        "A\n#line 42 \"other.c\"\nB\n");

   /* a #line argument is macro expanded, and __LINE__ there names the line
    * the '#' itself is on: the following line gets that number (C11 6.10.4) */
   run( cpp, "line-builtin",
        "a\n"
        "b\n"
        "#line __LINE__ \"test\"\n"
        "c\n"
        "#line 1\n"
        "d\n"
        "#line __LINE__ \"test\"\n"
        "e\n");

   /* a user macro in the operand is replaced too (C11 6.10.4) */
   run( cpp, "line-macro",
        "#define A 100\n"
        "#line A\n"
        "B;\n");

   run( cpp, "line-macro-file",
        "#define A 100\n"
        "#define F \"other.c\"\n"
        "#line A F\n"
        "B;\n");

   /* __LINE__ inside a macro argument is replaced where the token is written
    * (C11 6.10.3.1), so the two arguments carry different line numbers */
   run( cpp, "line-in-arguments",
        "#define AAA(a,b) a, b\n"
        "f()\n"
        "{\n"
        "AAA(__LINE__,\n"
        "__LINE__);\n"
        "}\n");

   /* GLSL ES 1.00 resolves a __LINE__ in a replacement list against the line
    * the list is rescanned on - the line of the closing parenthesis - where
    * C11 and GCC use the line of the macro name (the C cases above). */
   mulle_cpp_destroy( cpp);

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_glsl_es_100;
   cpp = mulle_cpp_create( config);

   run( cpp, "glsl-line-in-replacement",
        "#define BBB        __LINE__, /*\n"
        "    */ __LINE__\n"
        "#define AAA(a,b) BBB, a, b\n"
        "vec4(AAA(__LINE__,\n"
        "        __LINE__\n"
        "        ));\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
