// prefer a local MulleCpp over one in import.h
#ifdef __has_include
# if __has_include( "MulleCpp.h")
#  import "MulleCpp.h"
# endif
#endif

// we wan't "import.h" always anyway
#import "import.h"

@class MulleCppFile;


@interface MulleCpp( File)

// quite the same as includeFileNamed:
- (MulleCppFile *) sourceFileNamed:(NSString *) string;

// this is used for ""
- (MulleCppFile *) includeFileNamed:(NSString *) string;
// this is used for <>
- (MulleCppFile *) systemIncludeFileNamed:(NSString *) string;

@end
