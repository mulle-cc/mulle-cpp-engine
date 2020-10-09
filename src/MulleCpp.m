#import "MulleCpp.h"

#import "import-private.h"

#import "MulleCppMacro.h"
#include <stdalign.h>
#include <setjmp.h>

#ifdef DEBUG
# define TRACE_MACRO
#endif


@implementation MulleCpp : NSObject

- (id) init
{
   _sysroot         = @"";

   _macros          = [NSMutableDictionary new];

   _builtinIncludes = [NSMutableArray new];
   _includes        = [NSMutableArray new];
   _quoteIncludes   = [NSMutableArray new];
   _systemIncludes  = [NSMutableArray new];

   return( self);
}


- (void) dealloc
{
   [_macros release];
   [super dealloc];
}


- (void) setMacro:(MulleCppMacro *) macro
           forKey:(NSString *) identifier
{
   NSParameterAssert( [identifier isKindOfClass:[NSString class]]);
   NSParameterAssert( [macro isKindOfClass:[MulleCppMacro class]]);

#ifdef TRACE_MACRO
   NSLog( @"MACRO define  %@", identifier);
#endif

   [_macros setObject:macro
                    forKey:identifier];
}

- (void) setRetainedMacro:(MulleCppMacro *) macro
                   forKey:(NSString *) identifier
{
   NSParameterAssert( [identifier isKindOfClass:[NSString class]]);
   NSParameterAssert( [macro isKindOfClass:[MulleCppMacro class]]);

   [_macros mulleSetRetainedObject:macro
                                 forKey:identifier];
}


- (MulleCppMacro *) macroForKey:(NSString *) identifier
{
   NSParameterAssert( [identifier isKindOfClass:[NSString class]]);

   return( [_macros objectForKey:identifier]);
}


- (void) removeMacroForKey:(NSString *) identifier
{
#ifdef TRACE_MACRO
   NSLog( @"MACRO undefine %@", identifier);
#endif
   [_macros removeObjectForKey:identifier];
}


- (void) dumpToFILE:(FILE *) fp
            options:(NSUInteger) options
{
   if( options & MulleCppDumpBuiltinIncludes)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "builtinIncludes    : ");
      fprintf( fp, "%s\n", [[_builtinIncludes description] UTF8String]);
   }
   if( options & MulleCppDumpSystemIncludes)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "systemIncludes     : ");
      fprintf( fp, "%s\n", [[_systemIncludes description] UTF8String]);
   }
   if( options & MulleCppDumpIncludes)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "includes           : ");
      fprintf( fp, "%s\n", [[_includes description] UTF8String]);
   }
   if( options & MulleCppDumpQuoteIncludes)
   {
      if( options & MulleCppDumpTitled)
         fprintf( fp, "quoteIncludes      : ");
      fprintf( fp, "%s\n", [[_quoteIncludes description] UTF8String]);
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


- (void) addToSystemIncludes:(NSString *) path
{
   [_systemIncludes addObject:path];
}


- (void) addToQuoteIncludes:(NSString *) path
{
   [_quoteIncludes addObject:path];
}


- (void) addToIncludes:(NSString *) path
{
   [_includes addObject:path];
}


- (void) addToBuiltinIncludes:(NSString *) path
{
   [_builtinIncludes addObject:path];
}

@end
