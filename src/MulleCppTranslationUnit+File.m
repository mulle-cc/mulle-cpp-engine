#import "MulleCpp+File.h"

#import "import-private.h"

#import "MulleCpp+File.h"
#import "MulleCppFile.h"
#import "MulleCppHeaderFile.h"
#import "MulleCppSourceFile.h"
#import "NSException+MulleCpp.h"

@interface MulleCpp( Private)

// used by include checking code
- (NSMutableDictionary *) _ifndefTable;
- (NSMutableSet *) _onceTable;
- (NSMutableSet *) _importTable;

@end


// https://gcc.gnu.org/onlinedocs/cpp/Once-Only-Headers.html#Once-Only-Headers
// CPP optimizes even further. It remembers when a header file has a wrapper
// ‘#ifndef’. If a subsequent ‘#include’ specifies that header, and the macro
// in the ‘#ifndef’ is still defined, it does not bother to rescan the file
// at all.

@implementation MulleCppTranslationUnit ( File)


- (MulleCppHeaderFile *) openHeaderFileNamed:(NSString *) name
                                searchMethod:(SEL) searchMethod
                            deduplicationSet:(NSMutableSet *) table
                                     isImport:(BOOL) isImport
{
   MulleCpp             *cpp;
   MulleCppHeaderFile   *file;
   NSString             *path;
   NSString             *wrapperKey;
   BOOL                 isSystemHeader;
   NSString             *directory;

   isSystemHeader = NO;
   path           = name;
   cpp            = [self cpp];
   assert( cpp);

   if( ! [path isAbsolutePath])
   {
      directory = [self directory];
      if( ! directory)
         directory = [cpp currentDirectoryPath];

      path = MulleObjCObjectPerformSelector3( cpp,
                                              searchMethod,
                                              name,
                                              directory,
                                              (id) &isSystemHeader);
      if( ! path)
         [NSException raise:MulleCppFileNotFoundException
                     format:@"%@ not found", name];
   }

   // #pragma once or #import check
   if( [table member:path])
   {
      if( [cpp traceFlags] & MulleCppTraceDeduplication)
         fprintf( stderr, "DONT INCLUDE %s (%s) again %s\n",
                          [name UTF8String], [path UTF8String],
                          isImport ? "(#import)" : "(#pragma once)");
      return( nil);
   }

   // for #includes to the #ifndef/#define/#endif check
   if( ! isImport)
   {
      wrapperKey = [[cpp _ifndefTable] objectForKey:path];
      if( wrapperKey && [cpp macroForKey:wrapperKey])
      {
         if( [cpp traceFlags] & MulleCppTraceDeduplication)
            fprintf( stderr, "DONT INCLUDE %s (%s) again (#ifndef wrapper)\n",
                                 [name UTF8String], [path UTF8String]);
         return( nil);
      }
   }

   file = [cpp openFileAtPath:path
                 cppFileClass:[MulleCppHeaderFile class]];
   if( ! file)
      [NSException raise:MulleCppFileNotFoundException
                     format:@"failed to read file at \"%@\"", path];

   [file setSystemHeader:isSystemHeader];
   [file setFilename:name];

   if( isImport)
   {
      [table addObject:path];
      [file setObjectiveC:YES];
   }

   if( [cpp traceFlags] & MulleCppTraceInclude)
      fprintf( stderr, "INCLUDE %s (%s)\n", [name UTF8String], [path UTF8String]);

   return( file);
}


// this is used for ""
- (MulleCppHeaderFile *) includeQuoteFileNamed:(NSString *) name
{
   return( [self openHeaderFileNamed:name
                        searchMethod:@selector( pathOfQuoteFileNamed:translationUnitDirectory:isSystemHeader:)
                    deduplicationSet:[_cpp _onceTable]
                            isImport:NO]);
}


- (MulleCppHeaderFile *) includeNextQuoteFileNamed:(NSString *) name
{
   return( [self openHeaderFileNamed:name
                        searchMethod:@selector( pathOfNextQuoteFileNamed:translationUnitDirectory:isSystemHeader:)
                    deduplicationSet:[_cpp _onceTable]
                            isImport:NO]);
}


- (MulleCppHeaderFile *) importQuoteFileNamed:(NSString *) name
{
   return( [self openHeaderFileNamed:name
                        searchMethod:@selector( pathOfQuoteFileNamed:translationUnitDirectory:isSystemHeader:)
                    deduplicationSet:[_cpp _importTable]
                            isImport:YES]);
}


// this is used for <>
- (MulleCppHeaderFile *) includeLozengeFileNamed:(NSString *) name
{
   return( [self openHeaderFileNamed:name
                        searchMethod:@selector( pathOfLozengeFileNamed:translationUnitDirectory:isSystemHeader:)
                    deduplicationSet:[_cpp _onceTable]
                            isImport:NO]);
}


- (MulleCppHeaderFile *) includeNextLozengeFileNamed:(NSString *) name
{
   return( [self openHeaderFileNamed:name
                        searchMethod:@selector( pathOfNextLozengeFileNamed:translationUnitDirectory:isSystemHeader:)
                    deduplicationSet:[_cpp _onceTable]
                            isImport:NO]);
}



- (MulleCppHeaderFile *) importLozengeFileNamed:(NSString *) name
{
   return( [self openHeaderFileNamed:name
                        searchMethod:@selector( pathOfLozengeFileNamed:translationUnitDirectory:isSystemHeader:)
                    deduplicationSet:[_cpp _importTable]
                            isImport:YES]);
}

@end
