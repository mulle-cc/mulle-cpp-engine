#ifdef __has_include
# if __has_include( "NSObject.h")
#  import "NSObject.h"
# endif
#endif

#import "import.h"

#import "cpp-lexer.h"

#import "import-private.h"

int    lexer_skip_space( struct lexer *l);
int    lexer_skip_space_on_same_line( struct lexer *l);
void   lexer_skip_all_on_same_line( struct lexer *l);
int    lexer_identifier_on_same_line( struct lexer *l);


// current token is ignored!
NSString         *lexer_identifier_as_string_on_same_line( struct lexer *l);
NSMutableArray   *lexer_grab_tokenarray_in_same_line( struct lexer *l);
