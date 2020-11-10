#ifdef __has_include
# if __has_include( "NSObject.h")
#  import "NSObject.h"
# endif
#endif

#import "import.h"

#import "cpp-lexer.h"

#import "import-private.h"


//
// TODO: prefix with _ because these are all not checking NULL
//
// 1: eof  0: done
int    lexer_skip_space( struct lexer *l);
// 1: eof/eol  0: done
int    lexer_skip_space_on_same_line( struct lexer *l);
void   lexer_skip_all_on_same_line( struct lexer *l);

// 1: eof/eol  -1: not an identifier  0: found
int    lexer_identifier_on_same_line( struct lexer *l);
// 1: eof/eol  -1: not a string  0: found
int    lexer_string_on_same_line( struct lexer *l);


// current token is ignored!
NSString         *lexer_identifier_as_string_on_same_line( struct lexer *l);
NSMutableArray   *lexer_grab_tokenarray_in_same_line( struct lexer *l);
NSArray          *lexer_grab_tokenarray_in_same_line_no_head_or_tail_space( struct lexer *l);

// used by #warning/#error
NSString  *lexer_string_for_unexpanded_tokens_in_same_line( struct lexer *l);
