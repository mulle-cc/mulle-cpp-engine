#import "MulleCppFile.h"

//
// An input file and every header has it's own cpp container
//
@interface MulleCppSourceFile : MulleCppFile

- (instancetype) initWithStandardInput;

- (NSEnumerator *) tokenEnumerator;

- (void) lexerLoop;  // useful for testing

@end