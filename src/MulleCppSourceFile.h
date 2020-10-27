#import "MulleCppFile.h"

//
// An input file and every header has it's own cpp container
//
@interface MulleCppSourceFile : MulleCppFile

- (instancetype) initWithStandardInput;

@end