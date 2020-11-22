// prefer a local MulleCppFile over one in import.h
#ifdef __has_include
# if __has_include( "MulleCppFileTokenEnumerator.h")
#  import "MulleCppFileTokenEnumerator.h"
# endif
#endif

// we wan't "import.h" always anyway
#import "import.h"


@interface MulleCppFileTokenEnumerator( Pragma)

+ (void) initializePragmas;

@end

enum mulle_cpp_directive_rval
   MulleCppDirectivePragma( MulleCppFileTokenEnumerator *self);
