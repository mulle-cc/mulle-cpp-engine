#import "MulleCppTokenEnumerator.h"

#import "import-private.h"

#import "MulleCpp.h"
#import "MulleCppFile.h"
#import "MulleCppMacro.h"
#import "MulleCppToken.h"
#import "MulleCppFileTokenEnumerator.h"
#import "NSException+MulleCpp.h"


#if defined( DEBUG) || defined( MULLE_TEST)
# define TRACE_TOKEN( token)  fprintf( stderr, "ENUMERATOR: %s\n", \
                                       token ? [[token debugDescription] UTF8String] : "nil")
#else
# define TRACE_TOKEN( token)
#endif


// keys of lexerInfo
NSString  *MulleCppLineKey      = @"line";
NSString  *MulleCppFilenameKey  = @"filename";
NSString  *MulleCppDirectoryKey = @"directory";
NSString  *MulleCppSourceKey    = @"source";
NSString  *MulleCppColumnKey    = @"column";


@implementation MulleCppTokenEnumeratorBase

+ (instancetype) newWithCpp:(MulleCpp *) cpp
{
   MulleCppTokenEnumeratorBase  *obj;

   NSParameterAssert( [cpp isKindOfClass:[MulleCpp class]]);

   obj       = NSAllocateObject( self, 0, NULL);
   obj->_cpp = [cpp retain];
   return( obj);
}

//
// the returned token from "nextObject" can be a reuse token, which we
// can't retain, so we copy all tokens instead
//
- (NSArray *) allObjects
{
   NSMutableArray   *array;
   IMP              impNext;
   SEL              selNext;
   IMP              impAdd;
   SEL              selAdd;
   MulleCppToken    *token;

   array   = [NSMutableArray array];
   selAdd  = @selector( mulleAddRetainedObject:);
   impAdd  = [array methodForSelector:selAdd];
   selNext = @selector( nextObject);
   impNext = [self methodForSelector:selNext];

   while( (token = MulleObjCIMPCall0( impNext, self, selNext)))
   {
      token = [token copy];
      NSParameterAssert( ! [token conformsToProtocol:@protocol( MulleCppReuseableToken)]);
      MulleObjCIMPCall( impAdd, array, selAdd, token);
   }
   return( array);
}

@end


@implementation MulleCppTokenEnumerator


static id   nil_nextObject( id self, SEL _cmd, void *param)
{
   return( nil);
}


+ (instancetype) newWithCpp:(MulleCpp *) cpp
{
   MulleCppTokenEnumerator  *obj;

   obj = [super newWithCpp:cpp];
   obj->_IMP               = nil_nextObject;
   obj->_handlesDirectives = YES;

   return( obj);
}


- (void) dealloc
{
   MulleCppReuseTokensDone( &_reuseTokenStorage);
   [_roverStack release];
   [_rover release];

   [super dealloc];
}


static MulleCppToken   *MulleCppTokenEnumeratorNextObject( MulleCppTokenEnumerator *self)
{
   MulleCppToken    *token;

   while( ! (token = _MulleCppTokenEnumeratorNextObject( self)))
      if( ! [self popEnumerator])
         break;

   return( token);
}


- (void) removeTrailingSpaceTokensFromArray:(NSMutableArray *) array
{
   MulleCppToken   *token;

   for(;;)
   {
      token = [array lastObject];
      if( ! [token isSpace])
         return;
      [array removeLastObject];
   }
}


//
// expandMacro will produce an enumerator for all macro tokens
// TODO: move elsewhere (but where ?)
- (NSEnumerator *) enumerateTokensOfMacro:(MulleCppMacro *) macro
{
   id               tokens;
   MulleCppMacro    *subMacro;
   MulleCppToken    *token;
   NSEnumerator     *rover;
   NSMutableArray   *arguments;
   NSString         *key;
   lexer_code_t     code;

   if( [macro isObjectMacro])
      return( [macro tokenEnumeratorWithCpp:_cpp
                                  arguments:nil]);

   // parse '(' <token>+, ... ') and then use this to invoke
   //
   // parse  #define X(a,b) as '(' <identifier> ',' ...) <identifier>
   // or  #define X
   //

   token = [self nextTokenIgnoringWhitespaceAndComments];
   if( [token tokenCode] != lexer_parenthesis_l)
      [NSException raise:MulleCppSyntaxException
                  format:@"'(' expected"];

   arguments = [NSMutableArray array];
   tokens    = [NSMutableArray array];
   for(;;)
   {
      token = [self nextTokenIgnoringWhitespaceAndComments];
      code  = [token tokenCode];
      switch( code)
      {
      case lexer_comma         :
      case lexer_parenthesis_r :
         [self removeTrailingSpaceTokensFromArray:tokens];
         [arguments addObject:tokens];
         // exit
         if( code == lexer_parenthesis_r)
            return( [macro tokenEnumeratorWithCpp:_cpp
                                        arguments:arguments]);
         tokens = [NSMutableArray array];
         continue;
      }

/* can flatten everything now, but do we want to ? we lose the stacktrace
   info then... but does anyone really care ?

      if( [token isIdentifier])
      {
         key      = [token object];
         subMacro = [_cpp macroForKey:key];
         if( subMacro)
         {
            [token release];

            rover = [self enumerateTokensOfMacro:subMacro];
            [tokens addObjectsFromArray:[rover allObjects]];
            continue;
         }
      }
*/
      token = [token copy];
      [tokens mulleAddRetainedObject:token];
   }
}


static MulleCppToken   *nextToken( MulleCppTokenEnumerator *self)
{
   MulleCppMacro    *macro;
   MulleCppToken    *token;
   NSEnumerator     *rover;
   NSString         *key;

   for(;;)
   {
      token = MulleCppTokenEnumeratorNextObject( self);
      //
      // if it is a pure lexer identifier, we still need to check for macros
      // unless we are in "pass-through" mode
      //
      if( ! [token isIdentifier])
         return( token);

      key   = [token object];
      macro = [self->_cpp macroForKey:key];
      if( ! macro)
         return( token);

      // recursion protection which is usally nil, so exploit this :)
      if( [self->_recursionProtectionIdentifier isEqualToString:key])
         return( token);

      // this can generate quite a few autoreleases, which we tidy up
      @autoreleasepool
      {
         rover = [self enumerateTokensOfMacro:macro];
         if( rover)  // macro can be empty
            [self pushEnumerator:rover];
      }
   }
}


- (MulleCppToken *) nextToken
{
   MulleCppToken  *token;

   token = nextToken( self);
   TRACE_TOKEN( token);
   return( token);
}


// nextObject is faster due to FCS
- (id) nextObject
{
   MulleCppToken  *token;

   token = nextToken( self);
   TRACE_TOKEN( token);
   return( token);
}


- (MulleCppToken *) nextTokenIgnoringWhitespaceAndComments
{
   MulleCppToken    *token;

   do
      token = nextToken( self);
   while( [token isSpace]);

   TRACE_TOKEN( token);
   return( token);
}


- (MulleCppToken *) nextUnexpandedToken
{
   MulleCppToken    *token;

   token = MulleCppTokenEnumeratorNextObject( self);
   TRACE_TOKEN( token);
   return( token);
}



- (NSMutableArray *) nextTokensOnSameLine
{
   NSMutableArray   *tokens;
   MulleCppToken    *token;

   tokens = [NSMutableArray array];

   do
   {
      token = nextToken( self);
      TRACE_TOKEN( token);
      [tokens addObject:token];
   }
   while( [token isSameLine]);

   return( tokens);
}


# pragma mark - inferior rover support

/*
 * Inferior rovers stack
 */
- (NSArray *) roverStack
{
   return( _roverStack);
}


- (struct MulleCppReuseTokens  *) reuseTokens
{
   if( _reuseTokens)
      return( _reuseTokens);

   // create on demand if not already set from somewhere
   _MulleCppReuseTokensInit( &_reuseTokenStorage);
   _reuseTokens = &_reuseTokenStorage;
   return( _reuseTokens);
}


- (NSUInteger) roverDepth
{
   NSUInteger   count;

   count  = [self->_roverStack count];
   count += self->_rover ? 1 : 0;
   return( count);
}


- (void) pushEnumerator:(NSEnumerator *) rover
{
   MulleCpp   *cpp;

   NSParameterAssert( [rover isKindOfClass:[NSEnumerator class]]);

   if( self->_rover)
   {
      [self->_rover tokenEnumeratorWillPush:self];
      if( ! self->_roverStack)
         self->_roverStack = [NSMutableArray new];
      [self->_roverStack mulleAddRetainedObject:self->_rover];
   }

   self->_rover = [rover retain];
   self->_IMP   = [rover methodForSelector:@selector( nextObject)];
   [self setRecursionProtectionIdentifier:[rover recursionProtectionIdentifier]];

   [self->_rover tokenEnumeratorDidPush:self];
}


- (NSEnumerator *) popEnumerator
{
   NSEnumerator   *rover;
   MulleCppFile   *file;
   MulleCppFile   *parent;
   Class          fileClass;
   NSEnumerator   *r;
   NSEnumerator   *previousRover;
   NSString       *identifier;

#ifdef TRACE_MACRO
   if( self->_rover)
      NSLog( @"MACRO pop     %@ (%ld->%ld)", _name ? _name : @"<array>",
                  (long) [self roverDepth],
                  (long) [self roverDepth] -1);
#endif
   // superflous to clean reuseTokens

   previousRover = self->_rover;
   [previousRover tokenEnumeratorWillPop:self];
   [previousRover autorelease];

   // this is the new one
   rover        = [self->_roverStack mulleRemoveLastObject];
   self->_rover = [rover retain];

   // macro enumerators will reset it in DidPop, If we ever get into a
   // situations where MacroEnumerators don't stack without holes on top
   // of each other, we may have to rethink this.
   [rover tokenEnumeratorDidPop:self];

   self->_IMP = [rover methodForSelector:@selector( nextObject)];
   if( ! self->_IMP)
      self->_IMP = nil_nextObject;

   // macro has recursionProtectionIdentifier set everyone else hasn't
   identifier = [rover recursionProtectionIdentifier];
   [self setRecursionProtectionIdentifier:identifier];

   return( rover);
}


- (void) popToFileTokenEnumerator
{
   Class   cls;

   cls = [MulleCppFileTokenEnumerator class];
   while( self->_rover && [self->_rover isKindOfClass:cls])
   {
      [(MulleCppFileTokenEnumerator *) self->_rover invalidate];
      [self popEnumerator];
   }
}


# pragma mark - lexerInfo stacktrace


- (NSDictionary *) lexerInfo
{
   return( [_rover lexerInfo]);
}


- (void) appendLexerInfosToArray:(NSMutableArray *) array
{
   id   rover;

   [super appendLexerInfosToArray:array];
   for( rover in _roverStack)
      [rover appendLexerInfosToArray:array];
}

- (NSArray *) stacktraceInfos
{
   NSMutableArray   *array;

   array = [NSMutableArray array];
   [self appendLexerInfosToArray:array];
   return( array);
}

@end


@implementation MulleCppInferiorTokenEnumerator

// called first time self is used by "rover"
- (void) tokenEnumeratorDidPush:(MulleCppTokenEnumerator *) rover
{
   struct MulleCppReuseTokens   *reuseTokens;
   MulleCpp                     *cpp;

   cpp = [rover cpp];
   assert( cpp);

   [self setRootEnumerator:rover];
   [self setCpp:cpp];

   reuseTokens = [rover reuseTokens];
   assert( reuseTokens);
   [self setReuseTokens:reuseTokens];
}


// called last time self is used by "rover"
- (void) tokenEnumeratorWillPop:(MulleCppTokenEnumerator *) rover
{
   [self setRootEnumerator:nil];
}

@end


@implementation NSEnumerator( MulleCppTokenEnumeratorStrackTrace)


- (struct MulleCppReuseTokens *) reuseTokens
{
   return( NULL);
}


- (NSString *) recursionProtectionIdentifier
{
   return( nil);
}


- (void) tokenEnumeratorWillPush:(MulleCppTokenEnumerator *) rover
{
}


- (void) tokenEnumeratorDidPush:(MulleCppTokenEnumerator *) rover
{
}


- (void) tokenEnumeratorWillPop:(MulleCppTokenEnumerator *) rover
{
}


- (void) tokenEnumeratorDidPop:(MulleCppTokenEnumerator *) rover
{
}


- (NSDictionary *) lexerInfo
{
   return( nil);
}


- (void) appendLexerInfosToArray:(NSMutableArray *) array
{
   NSDictionary     *info;

   info  = [self lexerInfo];
   if( info)
      [array addObject:info];
}

@end
