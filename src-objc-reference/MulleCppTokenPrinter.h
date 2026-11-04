#import "import.h"

struct lexer_token;


//
// This is a consumer for MulleCpp token output. The printToken: method
// is uses as the lexer_outputcallback. It prints the tokens to stdout.
//
@interface MulleCppTokenPrinter : NSObject

+ (void) printToken:(struct lexer_token *) t;

@end
