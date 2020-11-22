#import "MulleCppTokenEnumerator.h"

#import "import-private.h"

#import "MulleCpp.h"
#import "MulleCppFile.h"
#import "MulleCppMacro.h"
#import "MulleCppToken.h"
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

// the returned token from "nextObject" can be a reuse token, which we
// can't retain, so we copy all tokens instead
- (NSArray *) allObjects
{
   NSMutableArray  *array;
   IMP             impNext;
   SEL             selNext;
   IMP             impAdd;
   SEL             selAdd;
   MulleCppToken   *token;

   array   = [NSMutableArray array];
   selAdd  = @selector( mulleAddRetainedObject:);
   impAdd  = [array methodForSelector:selAdd];
   selNext = @selector( nextObject);
   impNext = [self methodForSelector:selNext];

   while( token = MulleObjCIMPCall0( impNext, self, selNext))
   {
      token = [token copy];
      MulleObjCIMPCall( impAdd, array, selAdd, token);
   }
   return( array);
}

@end


@implementation MulleCppTokenEnumerator

+ (instancetype) newWithCpp:(MulleCpp *) cpp
{
   MulleCppTokenEnumerator  *obj;

   obj = [super newWithCpp:cpp];
   _MulleCppReuseTokensInit( &obj->_reuseTokens);
   return( obj);
}

- (void) dealloc
{
   MulleCppReuseTokensDone( &_reuseTokens);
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
//
- (NSEnumerator *) enumerateTokensOfMacro:(MulleCppMacro *) macro
{
   id               tokens;
   MulleCppMacro    *subMacro;
   MulleCppToken    *token;
   NSEnumerator     *rover;
   NSMutableArray   *arguments;
   NSString         *key;
   lexer_opcode_t   opcode;

   if( [macro isObjectMacro])
      return( [macro tokenEnumeratorWithCpp:_cpp
                                  arguments:nil]);

   // parse '(' <token>+, ... ') and then use this to invoke
   //
   // parse  #define X(a,b) as '(' <identifier> ',' ...) <identifier>
   // or  #define X
   //

   token = [self nextTokenIgnoringWhitespaceAndComments];
   if( [token opcode] != lexer_parenthesis_l)
      [NSException raise:MulleCppSyntaxException
                  format:@"'(' expected"];

   arguments = [NSMutableArray array];
   tokens    = [NSMutableArray array];
   for(;;)
   {
      token  = [self nextTokenIgnoringWhitespaceAndComments];
      opcode = [token opcode];
      switch( opcode)
      {
      case lexer_comma         :
      case lexer_parenthesis_r :
         [self removeTrailingSpaceTokensFromArray:tokens];
         [arguments addObject:tokens];
         // exit
         if( opcode == lexer_parenthesis_r)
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
      [tokens mulleAddRetainedObject:token];
   }
}


- (MulleCppToken *) nextUnexpandedToken
{
   MulleCppToken    *token;

   token = MulleCppTokenEnumeratorNextObject( self);
   TRACE_TOKEN( token);
   return( token);
}


- (MulleCppToken *) nextToken
{
   MulleCppToken    *token;
   NSEnumerator     *rover;
   NSString         *key;
   MulleCppMacro    *macro;

next_token:
   token = MulleCppTokenEnumeratorNextObject( self);
   //
   // if it is a pure lexer identifier, we still need to check for macros
   // unless we are in "pass-through" mode
   //
   if( [token isIdentifier])
   {
      key   = [token object];
      NSParameterAssert( [key isKindOfClass:[NSString class]]);
      macro = [_cpp macroForKey:key];
      // recursion protection
      if( macro && ! [key isEqualToString:[macro name]])
      {
         // this can generate quite a few autoreleases, which we tidy up
         @autoreleasepool
         {
            rover = [self enumerateTokensOfMacro:macro];
            [self pushInferiorTokenEnumerator:rover];
         }
         goto next_token;
      }
   }

   TRACE_TOKEN( token);
   return( token);
}


- (id) nextObject
{
   return( [self nextToken]);
}


- (MulleCppToken *) nextTokenIgnoringWhitespaceAndComments
{
   MulleCppToken    *token;

   do
      token = MulleCppTokenEnumeratorNextObject( self);
   while( [token isSpace]);

   TRACE_TOKEN( token);
   return( token);
}

/*
 *
 */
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
      if( ! self->_roverStack)
         self->_roverStack = [NSMutableArray new];
      [self->_roverStack mulleAddRetainedObject:self->_rover];
   }

   self->_rover = [rover retain];
   self->_IMP   = [rover methodForSelector:@selector( nextObject)];
}


- (void) pushInferiorTokenEnumerator:(MulleCppInferiorTokenEnumerator *) rover
{
   MulleCpp   *cpp;

   NSParameterAssert( [rover isKindOfClass:[MulleCppInferiorTokenEnumerator class]]);

   cpp = [self cpp];
   assert( cpp);

   [self pushEnumerator:rover];

   [rover setRootEnumerator:self];
   [rover setCpp:cpp];
   [rover setReuseTokens:&_reuseTokens];
}


static id   nil_nextObject( id self, SEL _cmd, void *param)
{
   return( nil);
}


- (NSEnumerator *) popEnumerator
{
   NSEnumerator   *rover;
   MulleCppFile   *file;
   MulleCppFile   *parent;
   Class          fileClass;
   NSEnumerator   *r;

#ifdef TRACE_MACRO
   if( self->_rover)
      NSLog( @"MACRO pop     %@ (%ld->%ld)", _name ? _name : @"<array>",
                  (long) [self roverDepth],
                  (long) [self roverDepth] -1);
#endif
   // superflous to clean reuseTokens
   if( [self->_rover respondsToSelector:@selector( setRootEnumerator:)])
      [self->_rover setRootEnumerator:nil];

   file = (MulleCppFile *) self->_rover;

   // as
   fileClass = [MulleCppFile class];
   if( [file isKindOfClass:fileClass])
   {
      r = [self->_roverStack reverseObjectEnumerator];
      while( parent = [r nextObject])
         if( [parent isKindOfClass:fileClass])
            break;

      [_cpp file:parent
  didIncludeFile:file];
   }

   //
   [self->_rover autorelease];
   rover        = [self->_roverStack mulleRemoveLastObject];
   self->_rover = [rover retain];

   self->_IMP = [rover methodForSelector:@selector( nextObject)];
   if( ! self->_IMP)
      self->_IMP = nil_nextObject;

   return( rover);
}

# pragma mark - lexerInfo stacktrace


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
@end


@implementation NSEnumerator( MulleCppTokenEnumeratorStrackTrace)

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
