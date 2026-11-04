#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


static void   print_body( struct mulle_cpp_macro *macro)
{
   struct mulle_cpp_token   *token;
   char                     buf[ 64];
   size_t                   n;
   size_t                   i;

   for( i = 0; i < macro->nbody; i++)
   {
      token = macro->body[ i];
      n     = mulle_cpp_token_get_bytes( token, buf, sizeof( buf) - 1);
      buf[ n] = 0;
      mulle_printf( "[%s]", buf);
   }
}


static void   print_macro( struct mulle_cpp *cpp, const char *name)
{
   struct mulle_cpp_macro   *macro;
   size_t                   i;

   macro = mulle_cpp_find_macro( cpp, name);
   if( ! macro)
   {
      mulle_printf( "%s: <none>\n", name);
      return;
   }

   mulle_printf( "%s: function=%d variadic=%d nparams=%zu",
           macro->name,
           macro->is_function,
           macro->is_variadic,
           macro->nparams);
   for( i = 0; i < macro->nparams; i++)
      mulle_printf( " param[%zu]=%s", i, macro->params[ i]);
   if( macro->variadic_name)
      mulle_printf( " variadic_name=%s", macro->variadic_name);
   mulle_printf( " body=");
   print_body( macro);
   mulle_printf( "\n");
}


static void   feed( struct mulle_cpp *cpp, const char *text)
{
   struct mulle_cpp_token   *token;
   int                      rval;

   mulle_cpp_push_source( cpp, "macros", text, strlen( text));
   while( (rval = mulle_cpp_next_token( cpp, &token)) == mulle_cpp_ok)
      ;
}


int   main( int argc, char *argv[])
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;

   memset( &config, 0, sizeof( config));
   config.dialect.kind = mulle_cpp_dialect_c;

   cpp = mulle_cpp_create( config);

   feed( cpp, "#define FOO 42\n");
   print_macro( cpp, "FOO");

   feed( cpp, "#define ADD(a,b) a + b\n");
   print_macro( cpp, "ADD");

   feed( cpp, "#define LOG(fmt,...) fmt\n");
   print_macro( cpp, "LOG");

   feed( cpp, "#define TAIL(a,...) a\n");
   print_macro( cpp, "TAIL");

   /* empty object macro */
   feed( cpp, "#define EMPTY\n");
   print_macro( cpp, "EMPTY");

   /* redefinition replaces */
   feed( cpp, "#define FOO 43\n");
   print_macro( cpp, "FOO");

   /* undef removes */
   feed( cpp, "#undef FOO\n");
   print_macro( cpp, "FOO");

   /* -D style installation */
   mulle_cpp_define_macro( cpp, "BAR=7");
   print_macro( cpp, "BAR");

   mulle_cpp_define_macro( cpp, "MUL(x,y)=x*y");
   print_macro( cpp, "MUL");

   mulle_cpp_define_macro( cpp, "BARE");
   print_macro( cpp, "BARE");

   mulle_cpp_undef_macro( cpp, "BAR");
   print_macro( cpp, "BAR");

   mulle_cpp_destroy( cpp);
   return( 0);
}
