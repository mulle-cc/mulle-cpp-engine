#import "MulleCppTokenScanner.h"

#include <ctype.h>
#include <string.h>
#include <stdio.h>


@implementation MulleCppTokenScanner

//
// tailored to CppTokenPrinter. Doesn't do hex decode
//
static int  scan_c_string( uint8_t *s, uint8_t *sentinel)
{
   int   c;

   // trailing " ignore
   sentinel = sentinel - 1;
   if( s >= sentinel)
   {
      fprintf( stderr, "missing c string\n");
      return( -1);
   }

   // leading " ignore
   if( *s++ != '"')
   {
      fprintf( stderr, "missing leading double quote\n");
      return( -1);
   }


   while( s < sentinel)
   {
      c = *s++;
      if( c != '\\')
      {
         putchar( c);
         continue;
      }

      if( s >= sentinel)
      {
         fprintf( stderr, "unfinished escape\n");
         return( -1);
      }

      switch( *s++)
      {
      default :
         fprintf( stderr, "unknown escape\n");
         return( -1);

      case 'a'  : putchar( '\a'); break;
      case 'b'  : putchar( '\b'); break;
      case 'f'  : putchar( '\f'); break;
      case 'n'  : putchar( '\n'); break;
      case 'r'  : putchar( '\r'); break;
      case 't'  : putchar( '\t'); break;
      case 'v'  : putchar( '\v'); break;
      case '\'' : putchar( '\''); break;
      case '?'  : putchar( '\?'); break;
      case '"'  : putchar( '"');  break;
      case '\\' : putchar( '\\'); break;
      case '0'  :
      case '1'  :
      case '2'  :
      case '3'  :
      case '4'  :
      case '5'  :
      case '6'  :
      case '7'  :
         if( &s[ 1] >= sentinel ||
            (s[ 0] < '0' || s[ 0] > '7') ||
            (s[ 1] < '0' || s[ 1] > '7'))
         {
            fprintf( stderr, "unfinished octal\n");
            return( -1);
         }
         putchar( ((s[ -1] - '0') << 6) |
                  ((s[  0] - '0') << 3) |
                  ((s[ +1] - '0') << 0));
         s += 2;
         break;
      }
   }

   if( *s != '"')
   {
      fprintf( stderr, "missing trailing double quote\n");
      return( -1);
   }
   return( 0);
}


static int   scan_line( uint8_t *s, uint8_t *sentinel)
{
   uint8_t   *cstring;
   int       state;

   cstring = (uint8_t *) strchr( (char *) s, ':');
   if( ! cstring)
   {
      fprintf( stderr, "malformed token stream\n");
      return( -1);
   }
   cstring++;

   state = lexer_state_for_c_string( s);
   if( state == -1)
      state = lexer_error_for_c_string( s);

   switch( state)
   {
   case -1 :
      fprintf( stderr, "unknown token command\n");
      return( -1);

   case lexer_characters :
      putchar( '\'');
      if( scan_c_string( cstring, sentinel))
         return( -1);
      putchar( '\'');
      break;

   case lexer_string :
      putchar( '"');
      if( scan_c_string( cstring, sentinel))
         return( -1);
      putchar( '"');
      break;

   default         :
      if( scan_c_string( cstring, sentinel))
         return( -1);
   }
   return( 0);
}


// this is outdated!!
+ (BOOL) scanTokenStream:(NSData *) data
{
   int       c;
   uint8_t   *input;
   uint8_t   *sentinel;
   uint8_t   *s;
   int       offset;

   input    = (void *) [data bytes];
   sentinel = &input[ [data length]];
   s        = input;
   offset   = -1;

   for(; input < sentinel;)
   {
      c = *input++;
      if( c == '\r')
      {
         if( input < sentinel && *input == '\n')
         {
            offset = -2;
            input++;
         }
         c = '\n';
      }

      if( c != '\n')
         continue;

      if( scan_line( s, &input[ offset]))
         return( NO);

      s      = input;
      offset = -1;
   }

   if( s < sentinel)
      if( scan_line( s, sentinel))
         return( NO);

   return( YES);
}

@end
