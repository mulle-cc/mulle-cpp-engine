#import "MulleCppMacroTokenEnumerator.h"

#import "import-private.h"

#import "MulleCpp.h"
#import "MulleCppMacro.h"
#import "MulleCppToken.h"
#import "MulleCppFile.h"
#import "NSException+MulleCpp.h"


#if defined( DEBUG) || defined( MULLE_TEST)
# define TRACE_TOKEN( token)  fprintf( stderr, "ENUMERATOR: %s\n", \
                                       token ? [[token debugDescription] UTF8String] : "nil")
#else
# define TRACE_TOKEN( token)
#endif



@implementation MulleCppMacroTokenEnumerator

+ (instancetype) newWithExpandedTokens:(NSArray *) tokens
{
   MulleCppMacroTokenEnumerator   *obj;

   obj         = NSAllocateObject( self, 0, NULL);
   obj->_rover = [[tokens objectEnumerator] retain];

   return( obj);
}


- (void) dealloc
{
   [_rover release];

   [super dealloc];
}


- (id) nextToken
{
   return( [_rover nextObject]);
}


- (id) nextObject
{
   return( [_rover nextObject]);
}


- (NSString *) recursionProtectionIdentifier
{
   return( [self name]);
}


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

@end

