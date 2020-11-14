#import "MulleCppTokenPrinter.h"

#import "import-private.h"

#include <ctype.h>


@implementation MulleCppTokenPrinter


static void   print_as_cstring( mulle_utf8_t *s, int len)
{
   mulle_utf8_t   *sentinel;
   int            c;

   for( sentinel = &s[ len]; s < sentinel;)
   {
      c = *s++;
      switch( c)
      {
      case '\a' : putchar( '\\'); putchar( 'a');  break;
      case '\b' : putchar( '\\'); putchar( 'b');  break;
      case '\f' : putchar( '\\'); putchar( 'f');  break;
      case '\n' : putchar( '\\'); putchar( 'n');  break;
      case '\r' : putchar( '\\'); putchar( 'r');  break;
      case '\t' : putchar( '\\'); putchar( 't');  break;
      case '\v' : putchar( '\\'); putchar( 'v');  break;
      case '\'' : putchar( '\\'); putchar( '\''); break;
      case '?'  : putchar( '\\'); putchar( '?');  break;
      case '"'  : putchar( '\\'); putchar( '"');  break;
      case '\\' : putchar( '\\'); putchar( '\\'); break;
      default   :
         if( isprint( c))
         {
            putchar( c);
            break;
         }
         putchar( '\\');
         putchar( ((c >> 6) & 007) + '0');
         putchar( ((c >> 3) & 007) + '0');
         putchar( (c & 007)        + '0');
         break;
      }
   }
}

// this is outdated!!
+ (void) printToken:(struct lexer_token *) t
{
   struct lexer_range                  range;
   struct lexer_rangearrayenumerator   rover;
   char                                *s;
   char                                *sep;

   s = lexer_state_c_string_description( t->opcode);
   if( ! s)
      s = lexer_error_c_string_description( t->opcode);
   if( s)
      printf( "%s:", s);
   else
      printf( "%d:", (int) t->opcode);

   if( _lexer_rangearray_get_used_as_length( &t->ranges))
   {
      putchar( '\"');

      sep   = "";
      rover = lexer_rangearray_enumerate( &t->ranges);
      while( _lexer_rangearrayenumerator_next( &rover, &range))
      {
         switch( t->opcode)
         {
         case lexer_characters :
         case lexer_string     :
            print_as_cstring( &range.start[ 1], (int) (range.end - range.start) - 2);
            break;

         default :
            print_as_cstring( range.start, (int) (range.end - range.start));
         }
      }
      lexer_rangearrayenumerator_done( &rover);

      putchar( '\"');
   }

   printf( "\n");
}

@end
