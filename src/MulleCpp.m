#import "MulleCpp.h"

#import "import-private.h"

#import "MulleCppMacro.h"
#import "MulleCppToken.h"
#import "MulleCppTranslationUnit.h"
#include <stdalign.h>
#include <setjmp.h>

#ifdef DEBUG
# define TRACE_MACRO
#endif



@interface NSArray ( PrettyPathArray)

- (NSArray *) prettyPathArray;

@end


@implementation NSArray ( PrettyPathArray)

- (NSArray *) prettyPathArray
{
   NSMutableArray   *array;
   NSString         *path;
   NSString         *s;
   NSString         *PWD;
   NSString         *HOME;
   NSUInteger       HOME_len;
   NSUInteger       PWD_len;

   HOME     = NSHomeDirectory();
   HOME_len = [HOME length];
   PWD      = [[NSFileManager defaultManager] currentDirectoryPath];
   PWD_len  = [PWD length];

   array = [NSMutableArray array];
   for( path in self)
   {
      if( [path hasPrefix:PWD])
      {
         s = [path substringFromIndex:PWD_len];
         s = [@"${PWD}" stringByAppendingPathComponent:s];
         [array addObject:s];
         continue;
      }
      if( [path hasPrefix:HOME])
      {
         s = [path substringFromIndex:HOME_len];
         s = [@"${HOME}" stringByAppendingPathComponent:s];
         [array addObject:s];
         continue;
      }
      [array addObject:path];
   }
   return( array);
}

@end


@implementation MulleCpp : NSObject

- (void) defineMacro:(MulleCppMacro *) macro
{
   [self setMacro:macro
           forKey:[macro name]];
}

- (void) undefineMacro:(MulleCppMacro *) macro
{
   [self removeMacroForKey:[macro name]];
}


- (void) defineMacroWithName:(NSString *) name
                integerValue:(NSInteger) value
{
   MulleCppMacro   *macro;

   macro = [MulleCppMacro newMacroWithName:name
                              integerValue:value];
   [self setRetainedMacro:macro
                   forKey:name];
}


- (void) defineMacroWithName:(NSString *) name
                 stringValue:(NSString *) value
{
   MulleCppMacro   *macro;

   macro = [MulleCppMacro newMacroWithName:name
                               stringValue:value];
   [self setRetainedMacro:macro
                   forKey:name];
}


//
// https://gcc.gnu.org/onlinedocs/cpp/Standard-Predefined-Macros.html
//
// Current values hardcoded for mulle-objc
//
- (void) addBuiltInMacros
{
   MulleCppMacro     *macro;
   NSDateFormatter   *formatter;
   NSDate            *now;
   NSString          *s;

   @autoreleasepool
   {
      // defined( <identifier>)  function macro
      macro = [MulleCppDefinedMacro new];
      [macro setName:@"defined"];
      [macro setFunctionMacro:YES];
      [macro addToParameters:@"arg"];
      [self setRetainedMacro:macro
                      forKey:@"defined"];

      // __TIME__ and __DATE__
      now       = [NSDate date];
      formatter = [NSDateFormatter object];
      [formatter setDateFormat:@"%H:%M:%S"];
      s         = [formatter stringFromDate:now];
      [self defineMacroWithName:@"__TIME__"
                    stringValue:s];

      [formatter setDateFormat:@"%b %d %Y"];
      s = [formatter stringFromDate:now];
      [self defineMacroWithName:@"__DATE__"
                    stringValue:s];

      // __FILE__ and __LINE__ (implicit names)
      macro = [MulleCppFileLineMacro new];
      [(MulleCppFileLineMacro *) macro setLineMacro:YES];
      [self setRetainedMacro:macro
                      forKey:@"__LINE__"];

      macro = [MulleCppFileLineMacro new];
      // [(MulleCppFileLineMacro *) macro setLineMacro:NO];
      [self setRetainedMacro:macro
                      forKey:@"__FILE__"];

      // THESE ARE VARIABLE
      // __STDC__  __STDC_VERSION__ __STDC_HOSTED__
      [self defineMacroWithName:@"__STDC__"
                   integerValue:1];
      // C11
      [self defineMacroWithName:@"__STDC_VERSION__"
                   integerValue:201112L];
      [self defineMacroWithName:@"__STDC_HOSTED__"
                   integerValue:1];

      // __OBJC__
      [self defineMacroWithName:@"__OBJC__"
                   integerValue:1];
   }
}


- (id) init
{
   MulleCppIntegerToken   *token;

   _sysroot          = @"";

   _macros           = [NSMutableDictionary new];

//   _builtinIncludes  = [NSMutableArray new];
   _includes         = [NSMutableArray new];
//   _quoteIncludes    = [NSMutableArray new];
   _systemIncludes   = [NSMutableArray new];

   _includeTable       = [NSMutableDictionary new];
   _quoteIncludeTable  = [NSMutableDictionary new];
   _systemIncludeTable = [NSMutableDictionary new];

   _onceTable          = [NSMutableSet new];
   _importTable        = [NSMutableSet new];

   _fileManager        = [NSFileManager new]; // to be able to place
                                              // delegates in it
   _currentDirectoryPath = [[_fileManager currentDirectoryPath] copy];

   [self addBuiltInMacros];

   return( self);
}


- (void) dealloc
{
   [_fileManager release];

   [_importTable release];
   [_onceTable release];
   [_systemIncludeTable release];
   [_quoteIncludeTable release];
   [_includeTable release];

   [_macros release];

   [super dealloc];
}


static void   homeland_security( NSString *identifier)
{
   if( [identifier isEqualToString:@"__cplusplus"])
      [NSException raise:NSGenericException
                  format:@"C++ ? You're doing it wrong."];
}


- (void) setMacro:(MulleCppMacro *) macro
           forKey:(NSString *) identifier
{
   NSParameterAssert( [identifier isKindOfClass:[NSString class]]);
   NSParameterAssert( [macro isKindOfClass:[MulleCppMacro class]]);

   homeland_security( identifier);

#ifdef TRACE_MACRO
   NSLog( @"MACRO define %@", identifier);
#endif
   assert( _macros);
   [_macros setObject:macro
               forKey:identifier];
}


- (void) setRetainedMacro:(MulleCppMacro *) macro
                   forKey:(NSString *) identifier
{
   NSParameterAssert( [identifier isKindOfClass:[NSString class]]);
   NSParameterAssert( [macro isKindOfClass:[MulleCppMacro class]]);

   homeland_security( identifier);

#ifdef TRACE_MACRO
   NSLog( @"MACRO define %@", identifier);
#endif
   assert( _macros);
   [_macros mulleSetRetainedObject:macro
                           forKey:identifier];
}


- (MulleCppMacro *) macroForKey:(NSString *) identifier
{
   NSParameterAssert( [identifier isKindOfClass:[NSString class]]);
   MulleCppMacro   *macro;

   macro = [_macros objectForKey:identifier];
#ifdef TRACE_MACRO
   NSLog( @"MACRO get    %@ -> %@", identifier, macro ? [macro name] : @"nil");
#endif
   return( macro);
}


- (void) removeMacroForKey:(NSString *) identifier
{
#ifdef TRACE_MACRO
   NSLog( @"MACRO undef  %@", identifier);
#endif
   [_macros removeObjectForKey:identifier];
}


- (void) dumpToFILE:(FILE *) fp
            options:(NSUInteger) options
{
   NSArray    *paths;

   if( options & MulleCppDumpSystemIncludes)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "systemIncludes     : ");
      paths = [[self systemIncludes] prettyPathArray];
      fprintf( fp, "%s\n", [[paths description] UTF8String]);
   }
   if( options & MulleCppDumpIncludes)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "includes           : ");
      paths = [[self includes] prettyPathArray];
      fprintf( fp, "%s\n", [[paths description] UTF8String]);
   }
   if( options & MulleCppDumpQuoteIncludes)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "quoteIncludes      : ");
      paths = [[self quoteIncludes] prettyPathArray];
      fprintf( fp, "%s\n", [[paths description] UTF8String]);
   }
   if( options & MulleCppDumpDefinitions)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "definitions        : ");
      fprintf( fp, "%s\n", [[_macros description] UTF8String]);
   }
   if( options & MulleCppDumpSysroot)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "sysroot            : ");
      fprintf( fp, "\"%s\"\n", [[_sysroot description] UTF8String]);
   }
   if( options & MulleCppDumpFlags)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "dumpingHeaderPaths : ");
      fprintf( fp, "%s\n", _dumpingHeaderPaths ? "YES" : "NO");
   }
}


- (void) dump
{
   [self dumpToFILE:stderr
            options:-1];
}


- (NSString *) absoluteFilePathForFileNamed:(NSString *) s
{
   NSParameterAssert( [_currentDirectoryPath isAbsolutePath]);
   NSParameterAssert( [s isKindOfClass:[NSString class]]);

   if( [s isAbsolutePath])
      return( s);

   return( [_currentDirectoryPath stringByAppendingPathComponent:s]);
}


- (void) addToSystemIncludes:(NSString *) name
{
   NSString   *path;

   path = [self absoluteFilePathForFileNamed:name];
   if( ! _systemIncludes)
      _systemIncludes = [NSMutableArray new];
   [_systemIncludes addObject:path];
}


- (void) addToQuoteIncludes:(NSString *) name
{
   NSString   *path;

   path = [self absoluteFilePathForFileNamed:name];
   if( ! _quoteIncludes)
      _quoteIncludes = [NSMutableArray new];
   [_quoteIncludes addObject:path];
}


- (void) addToIncludes:(NSString *) name
{
   NSString   *path;

   path = [self absoluteFilePathForFileNamed:name];
   if( ! _includes)
      _includes = [NSMutableArray new];
   [_includes addObject:path];
}

/*
 * All added by the compiler using MulleCPreprocessor
 */
- (void) addToBuiltins:(NSString *) name
{
   if( ! _builtins)
      _builtins = [NSMutableSet new];
   [_builtins addObject:name];
}


- (NSSet *) builtins
{
   return( _builtins);
}


- (void) addToFeatures:(NSString *) name
{
   if( ! _features)
      _features = [NSMutableSet new];
   [_features addObject:name];
}


- (NSSet *) features
{
   return( _features);
}


- (void) addToAttributes:(NSString *) name
{
   if( ! _attributes)
      _attributes = [NSMutableSet new];
   [_attributes addObject:name];
}


- (NSSet *) attributes
{
   return( _attributes);
}


- (void) addToExtensions:(NSString *) name
{
   if( ! _extensions)
      _extensions = [NSMutableSet new];
   [_extensions addObject:name];
}


- (NSSet *) extensions
{
   return( _extensions);
}

/*
- (void) addToBuiltinIncludes:(NSString *) path
{
   [_builtinIncludes addObject:path];
}
*/

- (void) setOnceForPath:(NSString *) path
{
   NSParameterAssert( [path isAbsolutePath]);
   [_onceTable addObject:path];
}


- (void) translationUnit:(MulleCppTranslationUnit *) tu
         didParseWarning:(NSString *) warning
                    line:(NSUInteger) line
                  column:(NSUInteger) column
{
   if( [_delegate respondsToSelector:@selector( cpp:translationUnit:didParseWarning:line:column:)])
   {
      [_delegate cpp:self
     translationUnit:tu
     didParseWarning:warning
                line:line
              column:1];
      return;
   }

   NSLog( @"%@:%ld:0: warning:%@", [tu filename], (long) line, warning);
}

@end
