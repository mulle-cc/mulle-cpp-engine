#import "MulleCpp+File.h"

#import "import-private.h"

#import "MulleCppFile.h"
#import "MulleCppHeaderFile.h"
#import "MulleCppSourceFile.h"
#import "NSException+MulleCpp.h"


#ifdef DEBUG
# define TRACE_INCLUDE
#endif

// https://gcc.gnu.org/onlinedocs/cpp/Once-Only-Headers.html#Once-Only-Headers
// CPP optimizes even further. It remembers when a header file has a wrapper
// ‘#ifndef’. If a subsequent ‘#include’ specifies that header, and the macro
// in the ‘#ifndef’ is still defined, it does not bother to rescan the file
// at all.

@implementation MulleCpp ( File)

// info dictionary:
//
//    path:         path of header in filesystem
//    tokenPath:    path of persisted tokens in filesystem
//
- (NSString *) searchFileNamed:(NSString *) name
                    searchPath:(NSArray *) searchPath
                    systemRoot:(NSString *) systemRoot
{
   NSString   *directory;
   NSString   *path;
   BOOL       isDirectory;
   BOOL       found;

   NSParameterAssert( ! [name isAbsolutePath]);

   for( directory in searchPath)
   {
      path = [directory stringByAppendingPathComponent:name];
      if( systemRoot)
         path = [systemRoot stringByAppendingPathComponent:path];

      found  = [_fileManager fileExistsAtPath:path
                                  isDirectory:&isDirectory];
      found &= ! isDirectory; // if uninitialized when found = 0 it don't matter since its '&'
      if( found)
         return( path);
   }
   return( nil);
}


- (NSString *) _pathOfSystemFileNamed:(NSString *) name
{
   NSString   *path;

   NSParameterAssert( ! [name isAbsolutePath]);

   path = [_systemIncludeTable objectForKey:name];
   if( ! path)
   {
      path = [self searchFileNamed:name
                        searchPath:_systemIncludes
                        systemRoot:_sysroot];
      if( path)
         [_systemIncludeTable setObject:path
                                 forKey:name];
   }
   return( path);
}


- (NSString *) _pathOfFileNamed:(NSString *) name
{
   NSString   *path;

   NSParameterAssert( ! [name isAbsolutePath]);

   path = [_includeTable objectForKey:name];
   if( ! path)
   {
      path = [self searchFileNamed:name
                        searchPath:_includes
                        systemRoot:_sysroot];
      if( path)
         [_includeTable setObject:path
                           forKey:name];
   }
   return( path);
}


- (NSString *) _pathOfQuoteFileNamed:(NSString *) name
{
   NSString   *path;
   BOOL       found;
   BOOL       isDirectory;

   NSParameterAssert( ! [name isAbsolutePath]);
   NSParameterAssert( [_currentDirectoryPath isAbsolutePath]);

   //
   // quote filename search looks into currentDirectoryPath path first
   // we do this here
   //
   path  = [_currentDirectoryPath stringByAppendingPathComponent:name];
   found = [_fileManager fileExistsAtPath:path
                              isDirectory:&isDirectory];
   found &= ! isDirectory;
   if( found)
      return( path);

   // so its relative and we need to search for it
   path = [_quoteIncludeTable objectForKey:name];
   if( ! path)
   {
      path = [self searchFileNamed:name
                        searchPath:_quoteIncludes
                        systemRoot:nil];
      if( path)
         [_quoteIncludeTable setObject:path
                                forKey:name];
   }
   return( path);
}


- (NSString *) pathOfLozengeFileNamed:(NSString *) name
                       isSystemHeader:(BOOL *) isSystemHeader
{
   NSString   *path;
   BOOL       dummy;

   NSParameterAssert( ! [name isAbsolutePath]);

   if( ! isSystemHeader)
      isSystemHeader = &dummy;

   path = [self _pathOfFileNamed:name];
   if( path)
   {
      *isSystemHeader = NO;
      return( path);
   }

   path = [self _pathOfSystemFileNamed:name];
   if( path)
      *isSystemHeader = YES;

   return( path);
}


- (NSString *) pathOfQuoteFileNamed:(NSString *) name
                     isSystemHeader:(BOOL *) isSystemHeader
{
   NSString   *path;
   BOOL       dummy;

   NSParameterAssert( ! [name isAbsolutePath]);

   if( ! isSystemHeader)
      isSystemHeader = &dummy;

   path = [self _pathOfQuoteFileNamed:name];
   if( path)
   {
      *isSystemHeader = NO;
      return( path);
   }

   return( [self pathOfLozengeFileNamed:name
                         isSystemHeader:isSystemHeader]);
}



static id   openFile( MulleCpp *self, NSString *path, Class cls)
{
   MulleCppFile  *file;
   NSString      *directory;

   file = [cls objectWithPath:path];
   if( ! file)
      return( file);

   [file setCpp:self];
   [file setDebugLexer:[self debugLexer]];
   [file setTokenizesWhitespaceAndComments:[self tokenizesWhitespaceAndComments]];

   directory = [path stringByDeletingLastPathComponent];
   [self setCurrentDirectoryPath:directory];
   return( file);
}


static MulleCppHeaderFile   *openHeaderFile( MulleCpp *self,
                                             NSString *name,
                                             SEL searchMethod,
                                             NSMutableSet *table,
                                             BOOL isImport)
{
   MulleCppHeaderFile   *file;
   NSString             *path;
   NSString             *wrapperKey;
   BOOL                 isSystemHeader;

   isSystemHeader = NO;
   path = name;
   if( ! [path isAbsolutePath])
   {
      path = MulleObjCObjectPerformSelector2( self, searchMethod, name, (id) &isSystemHeader);
      if( ! path)
         [NSException raise:MulleCppFileNotFoundException
                     format:@"%@ not found", name];
   }

   // #pragma once or #import check
   if( [table member:path])
   {
#ifdef TRACE_INCLUDE
      fprintf( stderr, "DONT INCLUDE %s (%s) already present\n",
                                          [name UTF8String], [path UTF8String]);
#endif
      return( nil);
   }

   // for #includes to the #ifndef/#define/#endif check
   if( ! isImport)
   {
      wrapperKey = [self->_ifndefTable objectForKey:path];
      if( wrapperKey && [self macroForKey:wrapperKey])
      {
#ifdef TRACE_INCLUDE
         fprintf( stderr, "DONT INCLUDE %s (%s) already present\n", [name UTF8String], [path UTF8String]);
#endif
         return( nil);
      }
   }

   file = openFile( self, path, [MulleCppHeaderFile class]);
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
#ifdef TRACE_INCLUDE
   fprintf( stderr, "INCLUDE %s (%s)\n", [name UTF8String], [path UTF8String]);
#endif
   return( file);
}


- (MulleCppSourceFile *) sourceFileNamed:(NSString *) name
{
   MulleCppSourceFile  *file;
   NSString            *path;
   NSString            *directory;

   path = name;
   if( ! [path isAbsolutePath])
      path = [[self currentDirectoryPath] stringByAppendingPathComponent:name];

   file = openFile( self, path, [MulleCppSourceFile class]);
   if( ! file)
      [NSException raise:MulleCppFileNotFoundException
                  format:@"source file %@ not found", name];
   [file setFilename:name];
#ifdef TRACE_INCLUDE
   fprintf( stderr, "SOURCE %s (%s)\n", [name UTF8String], [path UTF8String]);
#endif
   return( file);
}



// this is used for ""
- (MulleCppHeaderFile *) includeQuoteFileNamed:(NSString *) name
{
   return( openHeaderFile( self,
                           name,
                           @selector( pathOfQuoteFileNamed:isSystemHeader:),
                           _onceTable,
                           NO));
}


- (MulleCppHeaderFile *) importQuoteFileNamed:(NSString *) name
{
   return( openHeaderFile( self,
                           name,
                           @selector( pathOfQuoteFileNamed:isSystemHeader:),
                           _importTable,
                           YES));
}


// this is used for <>
- (MulleCppHeaderFile *) includeLozengeFileNamed:(NSString *) name
{
   return( openHeaderFile( self,
                           name,
                           @selector( pathOfLozengeFileNamed:isSystemHeader:),
                           _onceTable,
                           NO));
}


- (MulleCppHeaderFile *) importLozengeFileNamed:(NSString *) name
{
   return( openHeaderFile( self,
                           name,
                           @selector( pathOfLozengeFileNamed:isSystemHeader:),
                           _importTable,
                           YES));
}

@end
