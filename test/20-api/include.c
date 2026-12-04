#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


static int   include_cb( void *baton, const char *name, int system,
                         int is_next, int depth,
                         const char *including_path,
                         const void **bytes, size_t *length,
                         const char **resolved_name,
                         const char **resolved_path)
{
   (void) is_next;
   (void) depth;
   (void) including_path;
   (void) resolved_path;

   mulle_printf( "include(%s, system=%d)\n", name, system);

   if( ! strcmp( name, "a.h"))
   {
      *bytes        = "INCLUDED_A\n";
      *length       = strlen( "INCLUDED_A\n");
      *resolved_name = "a.h";
      return( 1);
   }
   if( ! strcmp( name, "sys.h"))
   {
      *bytes        = "SYSTEM_H\n";
      *length       = strlen( "SYSTEM_H\n");
      *resolved_name = "sys.h";
      return( 1);
   }
   if( ! strcmp( name, "once.h"))
   {
      *bytes        = "#pragma once\nONCE_BODY\n";
      *length       = strlen( "#pragma once\nONCE_BODY\n");
      *resolved_name = "once.h";
      return( 1);
   }
   if( ! strcmp( name, "macro.h"))
   {
      *bytes        = "MACRO_H\n";
      *length       = strlen( "MACRO_H\n");
      *resolved_name = "macro.h";
      return( 1);
   }
   if( ! strcmp( name, "ang.h"))
   {
      *bytes        = "ANGLE_H\n";
      *length       = strlen( "ANGLE_H\n");
      *resolved_name = "ang.h";
      return( 1);
   }
   return( 0);
}


static void   diag_cb( void *baton, const char *file, size_t line,
                       size_t column, int severity, const char *message)
{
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
   config.callbacks.include     = include_cb;
   config.callbacks.diagnostic  = diag_cb;

   cpp = mulle_cpp_create( config);

   run( cpp, "quote-include", "#include \"a.h\"\nafter\n");
   run( cpp, "angle-include", "#include <sys.h>\nafter\n");
   run( cpp, "import-once", "#import \"a.h\"\n#import \"a.h\"\nend\n");
   run( cpp, "pragma-once",
        "#include \"once.h\"\n#include \"once.h\"\nend\n");
   run( cpp, "diagnostics", "#warning watch out\n#error fatal\n");
   /* an include the callback can not resolve must be reported, not dropped */
   run( cpp, "missing-include", "#include \"nothere.h\"\nafter\n");
   /* C11 6.10.2: the operand is macro replaced, so the whole header name can
    * come from a macro, in either spelling */
   run( cpp, "macro-quote-include",
        "#define QUOTED \"macro.h\"\n#include QUOTED\nafter\n");
   run( cpp, "macro-angle-include",
        "#define ANGLED <ang.h>\n#include ANGLED\nafter\n");
   /* an operand that is not (and does not expand to) a header name, and a
    * directive with no operand at all */
   run( cpp, "not-a-header", "#include HEADER\nafter\n");
   run( cpp, "no-operand", "#include\nafter\n");

   mulle_cpp_destroy( cpp);
   return( 0);
}
