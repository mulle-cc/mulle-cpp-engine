#import "import.h"

#include <stdint.h>

/*
 *  (c) 2020 nat <|ORGANIZATION|>
 *
 *  version:  major, minor, patch
 */
#define MULLE_C_PREPROCESSOR_VERSION  ((0 << 20) | (7 << 8) | 56)


static inline unsigned int   MulleCPreprocessor_get_version_major( void)
{
   return( MULLE_C_PREPROCESSOR_VERSION >> 20);
}


static inline unsigned int   MulleCPreprocessor_get_version_minor( void)
{
   return( (MULLE_C_PREPROCESSOR_VERSION >> 8) & 0xFFF);
}


static inline unsigned int   MulleCPreprocessor_get_version_patch( void)
{
   return( MULLE_C_PREPROCESSOR_VERSION & 0xFF);
}


extern uint32_t   MulleCPreprocessor_get_version( void);

/*
   Add your library headers here for exposure to library
   consumers.
*/
// #import "MyClass.h"
#import "NSString+LexerRanges.h"
#import "NSObject+fputs.h"
#import "NSException+MulleCpp.h"

#import "MulleCpp.h"
#import "MulleCpp+Lexer.h"
#import "MulleCpp+File.h"
#import "MulleCppFile.h"
#import "MulleCppFile+Include.h"
#import "MulleCppMacro.h"
#import "MulleCppMacroTokenEnumerator.h"
#import "MulleCppHeaderFile.h"
#import "MulleCppSourceFile.h"
#import "MulleCppToken.h"
#import "MulleCppTokenEnumerator.h"
#import "MulleCppTokenFile.h"
#import "MulleCppFile.h"
#import "MulleCppFileTokenEnumerator.h"
#import "MulleCppFileTokenEnumerator+Directive.h"
#import "MulleCppFileTokenEnumerator+Pragma.h"
#import "MulleCppExpressionEvaluator.h"

// old stuff
#import "MulleCppTokenPrinter.h"
#import "MulleCppTokenScanner.h"
