// prefer a local MulleCppFileTokenEnumerator over one in import.h
#ifdef __has_include
# if __has_include( "MulleCppFileTokenEnumerator.h")
#  import "MulleCppFileTokenEnumerator.h"
# endif
#endif

// we wan't "import.h" always anyway
#import "import.h"

enum mulle_cpp_directive_rval
{
   cpp_directive_continue = 0,
   cpp_directive_next_token,
   cpp_directive_next_rover,
   cpp_directive_current_token
};



@interface MulleCppFileTokenEnumerator( Directive)

+ (void)  initializeDirectives;

@end


typedef enum mulle_cpp_directive_rval    mulle_cpp_directive_handler( MulleCppFileTokenEnumerator *self);

struct mulle_cpp_directive
{
   char                          *string;
   unsigned int                  length;
   mulle_cpp_directive_handler   *handler;
};


// not super sure why this is in the header
static inline
enum mulle_cpp_directive_rval   _mulle_cpp_call_directive( struct lexer *l,
                                                           MulleCppFileTokenEnumerator *self)
{
   int                                  _mulle_cpp_directive_index( struct lexer *l);
   extern struct mulle_cpp_directive    _mulle_cpp_directives[];
   enum mulle_cpp_directive_rval        rval;

   int   i;

   i    = _mulle_cpp_directive_index( l);
   rval = (*_mulle_cpp_directives[ i].handler)( self);
   return( rval);
}

enum mulle_cpp_directive_rval   _mulle_cpp_handle_implicit_line( MulleCppFileTokenEnumerator *self);
