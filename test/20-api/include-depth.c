#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


#define SELF_INCLUDE_TEXT   "#include \"self.h\"\n"


static int   self_include_cb( void *baton, const char *name, int system,
                              int is_next, int depth,
                              const char *including_path,
                              const void **bytes, size_t *length,
                              const char **resolved_name,
                              const char **resolved_path)
{
   (void) baton;
   (void) name;
   (void) system;
   (void) is_next;
   (void) depth;
   (void) including_path;
   (void) resolved_path;

   *bytes         = SELF_INCLUDE_TEXT;
   *length        = strlen( SELF_INCLUDE_TEXT);
   *resolved_name = "self.h";
   return( 1);
}


static void   diag_cb( void *baton, const char *file, size_t line,
                       size_t column, int severity, const char *message)
{
   (void) baton;
   (void) line;
   (void) column;

   mulle_printf( "diag(%d): %s: %s\n", severity, file ? file : "(null)", message);
}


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
   config.dialect.kind          = mulle_cpp_dialect_c;
   config.dialect.allow_include = 1;
   config.callbacks.include     = self_include_cb;
   config.callbacks.diagnostic  = diag_cb;

   cpp = mulle_cpp_create( config);

   /* an unguarded self including header used to recurse until the allocator
    * aborted the process (128 GB of RAM did not help) */
   run( cpp, "include-depth", "#include \"self.h\"\nend\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
