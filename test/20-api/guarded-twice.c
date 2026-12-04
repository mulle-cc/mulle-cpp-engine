#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


/*
 * A guarded header included twice, the second time skipped from its first line.
 * The comment in it mentions a directive, as glibc's sys/cdefs.h does:
 *
 *       #if defined __has_attribute && __has_attribute (...)
 *
 * Inside the skipped region that '#' is not a directive, and the '#if' it
 * pretends to be must not open a conditional: doing so leaves the guard's
 * group unterminated and aborts the second inclusion.
 */
static char   guarded_h[] =
"#ifndef G_H\n"
"#define G_H\n"
"#if 0\n"
"/* A comment may mention a directive:\n"
"   #if 0\n"
"   this is still comment text\n"
"*/\n"
"never\n"
"#endif\n"
"#if 1\n"
"BODY\n"
"#endif\n"
"#endif\n";


static int   include_cb( void *baton, const char *name, int system,
                         int is_next, int depth,
                         const char *including_path,
                         const void **bytes, size_t *length,
                         const char **resolved_name,
                         const char **resolved_path)
{
   (void) baton;
   (void) system;
   (void) is_next;
   (void) depth;
   (void) including_path;
   (void) resolved_path;

   if( ! strcmp( name, "guarded.h"))
   {
      *bytes         = guarded_h;
      *length        = strlen( guarded_h);
      *resolved_name = "guarded.h";
      return( 1);
   }
   return( 0);
}


static void   diag_cb( void *baton, const char *file, size_t line,
                       size_t column, int severity, const char *message)
{
   (void) baton;
   (void) column;

   mulle_printf( "diag(%d): %s:%zu: %s\n",
                 severity, file ? file : "(null)", line, message);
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
      mulle_printf( "[%s]\n", buf);
   }
   mulle_printf( "ok=%d\n", rval == mulle_cpp_eof);
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;

   memset( &config, 0, sizeof( config));
   config.dialect.kind          = mulle_cpp_dialect_c;
   config.dialect.allow_include = 1;
   config.callbacks.include     = include_cb;
   config.callbacks.diagnostic  = diag_cb;

   cpp = mulle_cpp_create( config);

   run( cpp, "guarded-twice",
        "#include \"guarded.h\"\n"
        "#include \"guarded.h\"\n"
        "after\n");
   mulle_printf( "has-error: %d\n", mulle_cpp_has_error( cpp) ? 1 : 0);

   mulle_cpp_destroy( cpp);
   return( 0);
}
