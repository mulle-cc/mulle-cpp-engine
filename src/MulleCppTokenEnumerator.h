#ifdef __has_include
# if __has_include( "NSEnumerator.h")
#  import "NSEnumerator.h"
# endif
#endif

#import "import.h"

#import "MulleCppToken.h"


@class MulleCpp;
@class MulleCppMacro;


@interface MulleCppTokenEnumeratorBase : NSEnumerator

@property( retain) MulleCpp                     *cpp;
@property( assign) struct MulleCppReuseTokens   *reuseTokens;

+ (instancetype) newWithCpp:(MulleCpp *) cpp;

@end


//
// the MulleCppTokenEnumerator is used for tokens by the API user
// This is used as the root enumerator, inferior enumerators are
// maintained in the _roverStack. _reuseTokenStorage is also shared
// with all the inferior rovers.
//
@interface MulleCppTokenEnumerator : MulleCppTokenEnumeratorBase
{
   NSMutableArray               *_roverStack;
 @private
   NSEnumerator                 *_rover;
   IMP                          _IMP;

   // used of reuseTokens is not set
   struct MulleCppReuseTokens   _reuseTokenStorage;
}

// queried by inferiors
@property( assign) BOOL   debugLexer;
// handles directives and therefore expands macros
@property( assign, getter=isHandlingDirectives) BOOL   handlesDirectives;
@property( copy) NSString                              *recursionProtectionIdentifier;


- (MulleCppToken *) nextToken;
- (MulleCppToken *) nextUnexpandedToken;
- (MulleCppToken *) nextTokenIgnoringWhitespaceAndComments;
- (NSArray *) nextTokensOnSameLine;
- (NSArray *) roverStack;

- (void) pushEnumerator:(NSEnumerator *) rover;
- (NSEnumerator *) popEnumerator;

- (NSArray *) stacktraceInfos;

- (void) popToFileTokenEnumerator;

- (NSEnumerator *) enumerateTokensOfMacro:(MulleCppMacro *) macro;

@end

//
// The inferior enumerators are used to lex files or expand macro tokens
// They are basically hidden on the MulleCppTokenEnumerator roverStack
//
@interface MulleCppInferiorTokenEnumerator : MulleCppTokenEnumeratorBase

@property( assign) MulleCppTokenEnumerator   *rootEnumerator;

@end


static inline MulleCppToken   *_MulleCppTokenEnumeratorNextObject( MulleCppTokenEnumerator *_self)
{
   struct { @defs( MulleCppTokenEnumerator); } *self = (void *) _self;

   if( ! self->_rover || ! self->_IMP)
      return( nil);

   return( MulleObjCIMPCall0( self->_IMP, self->_rover, @selector( nextObject)));
}


@interface NSEnumerator( MulleCppTokenEnumeratorStrackTrace)

- (NSDictionary *) lexerInfo;
- (NSString *) recursionProtectionIdentifier;
- (void) appendLexerInfosToArray:(NSMutableArray *) array;
- (struct MulleCppReuseTokens *) reuseTokens;

//
// default methods do nothing
// the receiver is the enumerator that gets pushed or popped
// the passed in enumerator is the root
//
// Your enumerator gets these messages in this order
// tokenEnumeratorDidPush  (once)
//    tokenEnumeratorWillPush
//    tokenEnumeratorDidPop
// tokenEnumeratorWillPop (once)
//

// rover will pop, means self is end of life
- (void) tokenEnumeratorWillPop:(MulleCppTokenEnumerator *) rover;

// rover did pop, means self is now active again
- (void) tokenEnumeratorDidPop:(MulleCppTokenEnumerator *) rover;

// rover will push, means self will be suspended
- (void) tokenEnumeratorWillPush:(MulleCppTokenEnumerator *) rover;

// rover did push, means self is now active for the first time
- (void) tokenEnumeratorDidPush:(MulleCppTokenEnumerator *) rover;

@end


// keys of lexerInfo
extern NSString  *MulleCppLineKey;      // = @"line";
extern NSString  *MulleCppFilenameKey;  // = @"filename";
extern NSString  *MulleCppDirectoryKey; // = @"directory";
extern NSString  *MulleCppSourceKey;    // = @"source";
extern NSString  *MulleCppColumnKey;    //  = @"column";

