#ifdef __has_include
# if __has_include( "NSEnumerator.h")
#  import "NSEnumerator.h"
# endif
#endif

#import "import.h"


@class MulleCpp;


@interface MulleCppTokenEnumerator : NSEnumerator
{
   NSMutableArray  *_roverStack;
 @private
   NSEnumerator    *_rover;
   IMP             _IMP;
}

@property( retain) MulleCpp   *cpp;
@property( copy ) NSString    *name;  // used for self referential checks
@property( retain) NSArray    *arguments;

- (void) pushEnumerator:(NSEnumerator *) rover;
- (NSEnumerator *) popEnumerator;

@end


@interface NSArray( MulleCppTokenEnumerator)

- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp;

@end
