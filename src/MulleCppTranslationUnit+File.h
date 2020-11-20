// prefer a local MulleCpp over one in import.h
#ifdef __has_include
# if __has_include( "MulleCpp.h")
#  import "MulleCpp.h"
# endif
#endif

// we wan't "import.h" always anyway
#import "import.h"


@class MulleCppHeaderFile;


@interface MulleCppTranslationUnit( File)

// this is used for "", added with -iquote
// will return NSNull if file has already been included or imported and
// can be safely not included again
- (MulleCppHeaderFile *) includeQuoteFileNamed:(NSString *) string;
- (MulleCppHeaderFile *) includeNextQuoteFileNamed:(NSString *) string;
- (MulleCppHeaderFile *) importQuoteFileNamed:(NSString *) string;

// this is used for <>, added with -I and -isystem
- (MulleCppHeaderFile *) includeLozengeFileNamed:(NSString *) string;
- (MulleCppHeaderFile *) includeNextLozengeFileNamed:(NSString *) string;
- (MulleCppHeaderFile *) importLozengeFileNamed:(NSString *) string;

@end

