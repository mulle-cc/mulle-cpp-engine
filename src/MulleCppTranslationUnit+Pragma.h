// prefer a local MulleCppTranslationUnit over one in import.h
#ifdef __has_include
# if __has_include( "MulleCppTranslationUnit.h")
#  import "MulleCppTranslationUnit.h"
# endif
#endif

// we wan't "import.h" always anyway
#import "import.h"


@interface MulleCppTranslationUnit( Pragma)

+ (void) initializePragmas;

@end

enum mulle_cpp_directive_rval
   MulleCppTranslationUnitDirectivePragma( MulleCppTranslationUnit *self);
