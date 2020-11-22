#ifdef __has_include
# if __has_include( "NSEnumerator.h")
#  import "NSEnumerator.h"
# endif
#endif

#import "import.h"

#import "MulleCppToken.h"


@class MulleCpp;


@interface MulleCppTokenEnumeratorBase : NSEnumerator

@property( retain) MulleCpp   *cpp;

+ (instancetype) newWithCpp:(MulleCpp *) cpp;

@end


@class MulleCppInferiorTokenEnumerator;

//
// the MulleCppTokenEnumerator is used for tokens by the API user
//
@interface MulleCppTokenEnumerator : MulleCppTokenEnumeratorBase
{
   NSMutableArray   *_roverStack;
 @private
   NSEnumerator     *_rover;
   IMP              _IMP;

   struct MulleCppReuseTokens   _reuseTokens;
   MulleCppToken                *_currentExpressionToken;
}

// queried by inferiors
@property( assign) BOOL   debugLexer;
// handles directives and therefore expands macros
@property( assign, getter=isHandlingDirectives) BOOL   handlesDirectives;


- (MulleCppToken *) nextToken;
- (MulleCppToken *) nextUnexpandedToken;
- (MulleCppToken *) nextTokenIgnoringWhitespaceAndComments;

- (void) pushEnumerator:(NSEnumerator *) rover;
- (NSEnumerator *) popEnumerator;

// adds convenience setup
- (void) pushInferiorTokenEnumerator:(MulleCppInferiorTokenEnumerator *) rover;

- (NSArray *) stacktraceInfos;

@end

//
// The inferior enumerators are used to lex files or expand macro tokens
//
@interface MulleCppInferiorTokenEnumerator : MulleCppTokenEnumeratorBase
{
   struct MulleCppReuseTokens       *_reuseTokens;  // shared with root
}
@property( assign) MulleCppTokenEnumerator      *rootEnumerator;
@property( assign) struct MulleCppReuseTokens   *reuseTokens;

@end


static inline MulleCppToken   *_MulleCppTokenEnumeratorNextObject( MulleCppTokenEnumerator *_self)
{
   struct { @defs( MulleCppTokenEnumerator); } *self = (void *) _self;

   return( MulleObjCIMPCall0( self->_IMP, self->_rover, @selector( nextObject)));
}


@interface NSEnumerator( MulleCppTokenEnumeratorStrackTrace)

- (NSDictionary *) lexerInfo;
- (void) appendLexerInfosToArray:(NSMutableArray *) array;

@end


// keys of lexerInfo
extern NSString  *MulleCppLineKey;      // = @"line";
extern NSString  *MulleCppFilenameKey;  // = @"filename";
extern NSString  *MulleCppDirectoryKey; // = @"directory";
extern NSString  *MulleCppSourceKey;    // = @"source";
extern NSString  *MulleCppColumnKey;    //  = @"column";

