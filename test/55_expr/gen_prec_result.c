#include <stdio.h>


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
   int    k;
   char   **p;
   char   **q;
   char   **sentinel;

   p        = binary_operators;
   sentinel = &p[ sizeof( binary_operators) / sizeof( *p)];

   printf( "#include <stdio.h>\n"
"\n"
"int   main( int argc, char *argv[])\n"
"{\n");

   while( p < sentinel)
   {
      q = binary_operators;
      while( q < sentinel)
      {
         for( i = -1; i <= 1; i++)
         {
            for( j = -1; j <= 1; j++)
            {
               for( k = -1; k <= 1; k++)
               {
                  printf( "   printf( \"%d %s %d %s %d = %%d\\n\", (%d %s %d %s %d));\n",
                                 i, *p, j, *q, k,
                                 i, *p, j, *q, k);
               }
            }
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
