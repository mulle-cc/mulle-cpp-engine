#import "MulleCppTokenEnumerator.h"

#import "import-private.h"

#import "MulleCpp.h"
#import "MulleCppMacro.h"
#import "MulleCppToken.h"
#import "MulleCppTranslationUnit.h"
#import "NSException+MulleCpp.h"


#if defined( DEBUG) || defined( MULLE_TEST)
# define TRACE_TOKEN( token)  fprintf( stderr, "ENUMERATOR: %s\n", \
                                       token ? [[token debugDescription] UTF8String] : "nil")
#else
# define TRACE_TOKEN( token)
#endif


@implementation MulleCppTokenEnumerator

- (void) dealloc
{
   [_roverStack release];
   [_rover release];

   [super dealloc];
}


- (id) nextObject
{
   MulleCppToken    *token;
   MulleCppMacro    *macro;
   NSString         *s;
   NSEnumerator     *rover;
   NSMutableArray   *arguments;
   NSMutableArray   *argumentTokens;
   NSUInteger       i;
   lexer_opcode_t   terminator;
   BOOL             expectCloser;

next_token:
   token = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
   if( ! token)
   {
      if( [self popEnumerator])
         goto next_token;
      TRACE_TOKEN( token);
      return( token);
   }

   /*
    * Do macro expansion, recursively
    */
   if( ! [token isIdentifier])
   {
      TRACE_TOKEN( token);
      return( token);
   }

   s = [token object];
   assert( s); // impossible to get an invalid identifier

   // https://gcc.gnu.org/onlinedocs/cpp/Self-Referential-Macros.html#Self-Referential-Macros
   if( [s isEqualToString:_name])
   {
      TRACE_TOKEN( token);
      return( token);
   }
   // check if the identifier is a known define
   assert( _cpp);
   macro = [_cpp macroForKey:s];
   if( ! macro)
   {
      TRACE_TOKEN( token);
      return( token);
   }

   // the define expands into a token stream, if this is an object
   // macro (no arguments), we just push its enumerator
   if( [macro isObjectMacro])
   {
      rover = [macro tokenEnumeratorWithCpp:_cpp
                                  arguments:nil];
      [self pushEnumerator:rover];
      goto next_token;
   }

   //
   // must be a macro call, so figure out the parameters to push
   //
   assert( [macro isFunctionMacro]);

   // skip whitespace, multiline is OK
   do
      token = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
   while( [token isSpace]);

   // grab tokens
   //
   // because of the stupid "defined x" vs "defined(x)", this is twice as
   // complicated now as it otherwise would need to be
   //
   arguments      = [NSMutableArray array];
   argumentTokens = [NSMutableArray array];

   // you can write #if defined( x) and #if defined x..
   // expect '('
   if( [token opcode] != lexer_parenthesis_l)
   {
      if( ! [macro isSpecialCppMacro])
         [NSException raise:MulleCppSyntaxException
                     format:@"Expected '("];

      // its a darned define x, or something compatible skip all whitespace
      // grab an identifier
      for(;;)
      {
         terminator = [token opcode];
         switch( terminator)
         {
         default :
            [NSException raise:MulleCppSyntaxException
                        format:@"missing identifier"];

         case lexer_whitespace  :
         case lexer_multiline_comment :
            break;

         case lexer_identifier :
            [argumentTokens addObject:token];
            [arguments addObject:argumentTokens];
            rover = [macro tokenEnumeratorWithCpp:_cpp
                                       arguments:arguments];
            [self pushEnumerator:rover];
            goto next_token;
         }
         token = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
      }
   }

   for(;;)
   {
      token      = MulleObjCIMPCall0( _IMP, _rover, @selector( nextObject));
      terminator = [token opcode];
      switch( terminator)
      {
      case 0  :
         // means we are at EOF here
         [NSException raise:MulleCppSyntaxException
                     format:@"closing ')' expected"];
         [argumentTokens addObject:token];
         continue;

      // expect ',' or ')'
      case lexer_eof :
         [NSException raise:MulleCppSyntaxException
                     format:@"missing argument"];

      case lexer_whitespace  :
      case lexer_eol_comment :
      case lexer_multiline_comment :
         // skip space when leading
         if( ! [argumentTokens count])
            continue;
         // fall thru

      default :
         [argumentTokens addObject:token];
         continue;

      case lexer_parenthesis_r :
      case lexer_comma         :
         // get rid of trailing whitespace
         while( token = [argumentTokens lastObject])
         {
            if( ! [token isSpace])
               break;
            [argumentTokens removeLastObject];
         }
         // no arguments before comma is apparently OK

         // set tokens as arguments[ i]
         [arguments addObject:argumentTokens];
         if( terminator != lexer_parenthesis_r)
         {
            argumentTokens = [NSMutableArray array];
            continue;
         }

         rover = [macro tokenEnumeratorWithCpp:_cpp
                                       arguments:arguments];
         [self pushEnumerator:rover];
         goto next_token;
      }
   }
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
   NSParameterAssert( [rover isKindOfClass:[NSEnumerator class]]);

#ifdef TRACE_MACRO
   NSLog( @"MACRO push    %@ (%ld->%ld)", _name ? _name : @"<array>",
               (long) [self roverDepth],
               (long) [self roverDepth] + 1);
#endif
   if( self->_rover)
   {
      if( ! self->_roverStack)
         self->_roverStack = [NSMutableArray new];
      [self->_roverStack mulleAddRetainedObject:self->_rover];
   }

   self->_rover = [rover retain];
   self->_IMP   = [rover methodForSelector:@selector( nextObject)];
}


static id   nil_nextObject( id self, SEL _cmd, void *param)
{
   return( nil);
}


- (NSEnumerator *) popEnumerator
{
   NSEnumerator   *rover;

#ifdef TRACE_MACRO
   if( self->_rover)
      NSLog( @"MACRO pop     %@ (%ld->%ld)", _name ? _name : @"<array>",
                  (long) [self roverDepth],
                  (long) [self roverDepth] -1);
#endif

   [self->_rover autorelease];

   rover  = [self->_roverStack mulleRemoveLastObject];

   self->_rover = [rover retain];
   self->_IMP   = [rover methodForSelector:@selector( nextObject)];

   if( ! self->_IMP)
      self->_IMP = nil_nextObject;

   return( rover);
}

# pragma mark - lexerInfo stacktrace

- (NSDictionary *) lexerInfo
{
   NSMutableDictionary   *info;
   NSString              *s;
   NSNumber              *nr;
   NSUInteger            line;

   info = [NSMutableDictionary dictionaryWithCapacity:5];
   s    = [_macro filename];
   if( ! s)
      s = @"<unknown>";  // or what ?
   [info setObject:s
            forKey:MulleCppFilenameKey];
   s = [_macro directory];
   if( s)
      [info setObject:s
               forKey:MulleCppDirectoryKey];
   line  = [_macro line];
   nr    = [NSNumber numberWithUnsignedInteger:line];
   [info setObject:nr
            forKey:MulleCppLineKey];
   //
   // TODO: pick current token, retrieve source and column from lexer
   //
   return( info);
}


- (void) appendLexerInfosToArray:(NSMutableArray *) array
{
   NSDictionary     *info;
   id               rover;

   info  = [self lexerInfo];
   [array addObject:info];

   for( rover in _roverStack)
      if( [rover respondsToSelector:@selector( appendLexerInfosToArray:)])
         [rover appendLexerInfosToArray:array];
}

@end


@implementation NSArray( MulleCppTokenEnumerator)

- (NSEnumerator *) tokenEnumeratorWithCpp:(MulleCpp *) cpp
{
   MulleCppTokenEnumerator   *rover;

   rover = [[MulleCppTokenEnumerator new] autorelease];
   [rover setCpp:cpp];
   [rover pushEnumerator:[self objectEnumerator]];

   return( rover);
}

@end
