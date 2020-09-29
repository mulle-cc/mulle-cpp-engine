#import "import.h"

struct lexer_token;


//
// Reconstitute a source file from token stream printed by MulleCppTokenPrinter
// The resulting file must be identical to the original.
// Useful for testing. You can't use the scanned tokens to feed the lexer. Use
// MulleCppTokenFile for a persistable format. Or maybe more easily just re-lex
// the source.
//
@interface MulleCppTokenScanner : NSObject

+ (BOOL) scanTokenStream:(NSData *) data;

@end
