#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


/*
 * Comments are whitespace (C11 5.1.1.2 translation phase 3): a comment may
 * precede a directive on the same line, and a comment inside a replacement
 * list must not become part of the body.
 */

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

   /* a comment in front of a directive does not stop it being a directive */
   run( cpp, "comment-before-define",
        "/*c*/ #define X 1\nfloat(X);\n");

   run( cpp, "comment-before-null",
        "/*sfd*/        # /* */\nfloat x;\n");

   run( cpp, "comment-before-if",
        "/*c*/ #if 1\nfloat x;\n#endif\n");

   /* a comment inside a replacement list is not part of the body */
   run( cpp, "comment-in-body",
        "#define A 1 /*x*/ 2\nA\n");

   run( cpp, "comment-in-body-tight",
        "#define A 1/*x*/2\nA\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
