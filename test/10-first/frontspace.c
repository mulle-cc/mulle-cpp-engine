#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>

#define FRONTSPACE  32
#define ALIGNMENT   16
#define MAGIC       0xCAFEBABEUL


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


static void   *last_frontspace;

static void   init_frontspace( void *frontspace,
                               struct mulle_cpp_token *token,
                               void *baton)
{
   unsigned long   *p;

   p    = (unsigned long *) frontspace;
   p[ 0] = MAGIC;
   /* remember the frontspace base for verification in main */
   last_frontspace = frontspace;
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_token     *token;
   const char                 *source;
   unsigned long              *p;
   int                        rval;

   memset( &config, 0, sizeof( config));
   config.dialect.kind               = mulle_cpp_dialect_c;
   config.token_layout.frontspace    = FRONTSPACE;
   config.token_layout.alignment     = ALIGNMENT;
   config.token_layout.init          = init_frontspace;

   cpp = mulle_cpp_create( config);

   source = "foo 42\n";
   mulle_cpp_push_source( cpp, "frontspace", source, strlen( source));

   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
   {
      p = (unsigned long *) last_frontspace;
      mulle_printf( "%-10s frontspace=%s alignment=%s\n",
              kind_name( token->kind),
              (char *) token - (char *) p == FRONTSPACE && p[ 0] == MAGIC
                 ? "ok" : "BAD",
              ((uintptr_t) token % ALIGNMENT) == 0 ? "ok" : "BAD");
   }
   mulle_printf( "eof\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
