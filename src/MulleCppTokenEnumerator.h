#ifdef __has_include
# if __has_include( "NSEnumerator.h")
#  import "NSEnumerator.h"
# endif
#endif

#import "import.h"


@class MulleCpp;
@class MulleCppMacro;

//
// the MulleCppTokenEnumerator is used for enumerating macro tokens
// this can get recursive as a macro can call another macro.
// It can also be used for enumerating
@interface MulleCppTokenEnumerator : NSEnumerator
{
   NSMutableArray  *_roverStack;
 @private
   NSEnumerator    *_rover;
   IMP             _IMP;
}

@property( retain) MulleCpp         *cpp;
@property( retain) MulleCppMacro    *macro;  // used for stacktrace
@property( copy) NSString           *name;   // used for self referential checks
@property( retain) NSArray          *arguments;

- (void) pushEnumerator:(NSEnumerator *) rover;
- (NSEnumerator *) popEnumerator;

- (NSDictionary *) lexerInfo;
- (NSArray *) appendLexerInfosToArray:(NSMutableArray *) array;
@end


@interface NSArray( MulleCppTokenEnumerator)

- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp;

@end
