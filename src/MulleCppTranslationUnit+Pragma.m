#import "MulleCppTranslationUnit+Pragma.h"

#import "import-private.h"

#import "MulleCppTranslationUnit+Directive.h"
#import "cpp-lexer.h"


@implementation MulleCppTranslationUnit ( Pragma)

/*
 *
 */
static enum mulle_cpp_directive_rval   handle_unknown_pragma( MulleCppTranslationUnit *self)
{
   struct lexer_token   *t;

   t = _lexer_get_token( &self->_lexer);
   t->opcode = pragma;     // pragma is first identifier after #pragma
   return( cpp_directive_current_token);
}

static enum mulle_cpp_directive_rval   handle_once_pragma( MulleCppTranslationUnit *self)
{
   return( cpp_directive_continue);
}


/* from https://gcc.gnu.org/onlinedocs/cpp/Line-Control.html
   #line linenum
   #line linenum filename
   #line anything else

   "anything else" is checked for macro calls, which are expanded.
   The result should match one of the above two forms.

   ‘#line’ directives alter the results of the __FILE__ and __LINE__ predefined
   macros from that point on. See Standard Predefined Macros.
*/
static enum mulle_cpp_directive_rval   handle_line_pragma( MulleCppTranslationUnit *self)
{
   // later on we emit a '# num <filename>'  line for the compiler....
   return( cpp_directive_continue);
}


#define n_cpp_pragmas   3


typedef enum mulle_cpp_directive_rval   cpp_pragma_handler( MulleCppTranslationUnit *self);

static struct cpp_pragma
{
   char                 *string;
   unsigned int         length;
   cpp_pragma_handler   *handler;
} cpp_pragmas[ n_cpp_pragmas] =
{
   { NULL,      0, handle_unknown_pragma  },

   { "once",    4, handle_once_pragma     },
   { "line",    4, handle_line_pragma     }
};

static NSUInteger   cpp_pragmas_hashes[ n_cpp_pragmas];


// return 0 for not found
static int   _cpp_pragma_index_for_lexer_token( struct lexer *l)
{
   unsigned int   i;
   size_t         length;

   // We know the collisions for the fnv1a hash (32 bit) for
   // various identifiers/keywords. anything <=5 has none.
   // check if the preprocessor needs to deal with it
   for( i = 1; i < n_cpp_pragmas; i++)
   {
      if( cpp_pragmas_hashes[ i] != l->hash)
        continue;

      length = _lexer_get_token_bytelength( l);
      if( length != cpp_pragmas[ i].length)
        continue;
      return( i);
   }
   return( 0);
}


+ (void) initializePragmas
{
   NSUInteger   i;

   if( cpp_pragmas_hashes[ 1])
      return;

   for( i = 1; i < n_cpp_pragmas; i++)
   {
      cpp_pragmas_hashes[ i] = _mulle_fnv1a( cpp_pragmas[ i].string,
                                             strlen( cpp_pragmas[ i].string));
   }
}



//
// #pragma is usually passed to the compiler except when its not
// for example: #pragma once
// #
enum mulle_cpp_directive_rval   mulle_cpp_handle_pragma( MulleCppTranslationUnit *self)
{
   int   i;

   //
   // check for an identifier after pragma ?
   //
   if( lexer_identifier_on_same_line( &self->_lexer))
   {
      i = _cpp_pragma_index_for_lexer_token( &self->_lexer);
      return( (cpp_pragmas[ i].handler)( self));
   }

   // should pass pragma as is to the compiler, convert token to
   // to pragma

   self->_lexer.token.opcode = pragma;
   return( 1); // return immediately
}


@end
