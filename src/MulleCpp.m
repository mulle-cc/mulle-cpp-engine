#import "MulleCpp.h"

#import "import-private.h"

#import "MulleCppMacro.h"
#import "MulleCppToken.h"
#import "MulleCppTranslationUnit.h"
#import "NSException+MulleCpp.h"
#include <stdalign.h>
#include <setjmp.h>

#ifdef DEBUG
# define TRACE_MACRO
# define TRACE_INCLUDE
#endif

@implementation MulleCppTranslationUnit( MulleCpp)

- (void) updateIncludeLine

{
   self->_includeLine = self->_directiveLine;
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
      [(MulleCppFileLineMacro *) macro setCpp:self];
      [self setRetainedMacro:macro
                      forKey:@"__LINE__"];

      macro = [MulleCppFileLineMacro new];
      // [(MulleCppFileLineMacro *) macro setLineMacro:NO];
      [(MulleCppFileLineMacro *) macro setCpp:self];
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

   _sysroot              = @"";

   _macros               = [NSMutableDictionary new];

//   _builtinIncludes    = [NSMutableArray new];
   _includes             = [NSMutableArray new];
//   _quoteIncludes      = [NSMutableArray new];
   _systemIncludes       = [NSMutableArray new];

   _includeTable         = [NSMutableDictionary new];
   _quoteIncludeTable    = [NSMutableDictionary new];
   _systemIncludeTable   = [NSMutableDictionary new];

   _onceTable            = [NSMutableSet new];
   _importTable          = [NSMutableSet new];

   _fileManager          = [NSFileManager new]; // to be able to place
                                              // delegates in it
   _currentDirectoryPath = [[_fileManager currentDirectoryPath] copy];

   [self addBuiltInMacros];

   return( self);
}


- (void) dealloc
{
   [_fileManager release];

   [_ifndefTable release];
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
      [NSException raise:MulleCppGenericFatalException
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

#ifdef TRACE_INCLUDE
   fprintf( stderr, "ONCE INCLUSION guard for %s\n", [path UTF8String]);
#endif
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


- (void) translationUnit:(MulleCppTranslationUnit *) tu
         willIncludeFile:(MulleCppFile *) file
{
   [self setCurrentTranslationUnit:file];
   [file setDebugLexer:[tu debugLexer]];  // here a good place ?
   [tu updateIncludeLine];

   if( [_delegate respondsToSelector:@selector( cpp:translationUnit:willIncludeFile:)])
   {
      [_delegate cpp:self
     translationUnit:tu
     willIncludeFile:file];
   }
}


- (void) translationUnit:(MulleCppTranslationUnit *) tu
          didIncludeFile:(MulleCppFile *) file
{
   NSString   *wrapperKey;

   // memorize if file is protected by #ifndef #define #endif (gcc style)
   if( wrapperKey = [file wrapperInclusionKey])
   {
#ifdef TRACE_INCLUDE
      fprintf( stderr, "DETECTED INCLUSION guard \"%s\" for %s\n",
                          [wrapperKey UTF8String],
                          [[file path] UTF8String]);
#endif
      if( ! _ifndefTable)
         _ifndefTable = [NSMutableDictionary new];
      [_ifndefTable setObject:wrapperKey
                       forKey:[file path]];
   }

   [self setCurrentTranslationUnit:tu];
   [tu updateIncludeLine]; // should be 0 now

   if( [_delegate respondsToSelector:@selector( cpp:translationUnit:didIncludeFile:)])
   {
      [_delegate cpp:self
     translationUnit:tu
      didIncludeFile:file];
   }
}

@end
