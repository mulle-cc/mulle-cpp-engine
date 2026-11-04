#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <stdio.h>
#include <string.h>


static char   *kind_name( enum mulle_cpp_token_kind kind)
{
   switch( kind)
   {
   case mulle_cpp_token_whitespace : return( "whitespace");
   case mulle_cpp_token_newline    : return( "newline");
   case mulle_cpp_token_identifier : return( "identifier");
   case mulle_cpp_token_number     : return( "number");
   case mulle_cpp_token_string     : return( "string");
   case mulle_cpp_token_characters : return( "characters");
   case mulle_cpp_token_operator   : return( "operator");
   case mulle_cpp_token_directive  : return( "directive");
   case mulle_cpp_token_eof        : return( "eof");
   default                         : return( "unknown");
   }
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_token     *token;
   const char                 *source;
   char                       buf[ 256];
   int                        rval;

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_c;

   cpp = mulle_cpp_create( config);

   source = "#define FOO 1\n"
            "int x = 0x1F + 'a' * \"hi\";\n"
            "#if FOO\n"
            "FOO\n"
            "#endif\n"
            "// trailing comment\n"
            "   #define BAR 2\n";
   mulle_cpp_push_source( cpp, "tokens", source, strlen( source));

   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      size_t   n;

      n        = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n]  = 0;
      printf( "%3lu %-10s [%s]\n", (unsigned long) token->line,
              kind_name( token->kind), buf);
   }
   printf( "eof\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
