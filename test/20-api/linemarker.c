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
            printf( "[%s]@%lu\n", buf, (unsigned long) token->line);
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

   mulle_cpp_destroy( cpp);
   return( 0);
}
