#include <stdio.h>


static char   *unary_operators[] =
{
   "-",
   "+",
   "!",
   "~"
};


//
// create a C file that runs all binary operator combinations applicable to
// integer calculations
//
static char   *binary_operators[] =
{
   "^",
   ",",
   ">",
   "<",
   "-",
//   lexer_percent,
   "+",
//   lexer_slash,       // test separately
   "*",

   "&&",
   "||",
   "==",
   ">=",
   ">>",
   "<=",
   "<<",
   "!="
};


int   main( int argc, char *argv[])
{
   int    i;
   int    j;
   char   **p;
   char   **q;
   char   **r;
   char   **sentinel_u;
   char   **sentinel_b;

   sentinel_b = &binary_operators[ sizeof( binary_operators) / sizeof( *p)];
   sentinel_u = &unary_operators[ sizeof( unary_operators) / sizeof( *p)];

   printf( "#include <stdio.h>\n"
"\n"
"int   main( int argc, char *argv[])\n"
"{\n");

   p = unary_operators;
   while( p < sentinel_u)
   {
      q = binary_operators;
      while( q < sentinel_b)
      {
         r = unary_operators;
         while( r < sentinel_u)
         {
            for( i = 0; i <= 1; i++)
            {
               for( j = 0; j <= 1; j++)
               {
                  printf( "   printf( \"%s %d %s %s %d = %%d\\n\", (%s %d %s %s %d));\n",
                                 *p, i, *q, *r, j,
                                 *p, i, *q, *r, j);
               }
            }
            ++r;
         }
         ++q;
      }
      ++p;
   }

   printf( "\n"
"   return( 0);\n"
"}\n");

   return( 0);
}
