#import "MulleCpp+File.h"

#import "import-private.h"

#import "MulleCppFile.h"
#import "MulleCppHeaderFile.h"
#import "MulleCppSourceFile.h"
#import "NSException+MulleCpp.h"


// https://gcc.gnu.org/onlinedocs/cpp/Once-Only-Headers.html#Once-Only-Headers
// CPP optimizes even further. It remembers when a header file has a wrapper
// ‘#ifndef’. If a subsequent ‘#include’ specifies that header, and the macro
// in the ‘#ifndef’ is still defined, it does not bother to rescan the file
// at all.

@implementation MulleCpp ( File)

// info dictionary:
//
//                    path: path of header in filesystem
//               tokenPath: path of persisted tokens in filesystem
//  ignoreUntilAndOverPath: directory for include_next to pass over
//
- (NSString *) searchFileNamed:(NSString *) name
                    searchPath:(NSArray *) searchPath
                    systemRoot:(NSString *) systemRoot
   ignoreUntilAndIncludingPath:(NSString **) p_ignorePath
{
   NSString   *directory;
   NSString   *path;
   BOOL       isDirectory;
   BOOL       found;
   NSString   *ignorePath;

   NSParameterAssert( ! [name isAbsolutePath]);

   if( p_ignorePath)
      ignorePath = *p_ignorePath;
   else
   {
      ignorePath = nil;
      p_ignorePath = &ignorePath;
   }

   for( directory in searchPath)
   {
      path = [directory stringByAppendingPathComponent:name];
      if( systemRoot)
         path = [systemRoot stringByAppendingPathComponent:path];

      // can't compare against directory here, because of <sys/include> not
      // matching (would be ignorePath: /usr/include/sys but directory
      // /usr/include
      if( ignorePath)
      {
         if( [ignorePath isEqualToString:[path stringByDeletingLastPathComponent]])
         {
            *p_ignorePath =
            ignorePath    = nil;
         }
         continue;
      }

      found  = [_fileManager fileExistsAtPath:path
                                  isDirectory:&isDirectory];
      found &= ! isDirectory; // if uninitialized when found = 0 it don't matter since its '&'
      if( _traceFlags & MulleCppTraceSearch)
         fprintf( stderr, "SEARCH \"%s\" in \"%s\" -> %s\n",
                           [name UTF8String], [path UTF8String], found ? "YES" : "NO");
      if( found)
         return( path);
   }
   return( nil);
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
                        systemRoot:_sysroot
       ignoreUntilAndIncludingPath:NULL];
      if( path)
         [_includeTable setObject:path
                           forKey:name];
   }
   return( path);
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
                        systemRoot:_sysroot
       ignoreUntilAndIncludingPath:NULL];
      if( path)
         [_systemIncludeTable setObject:path
                                 forKey:name];
   }
   return( path);
}



- (NSString *) pathOfLozengeFileNamed:(NSString *) name
             translationUnitDirectory:(NSString *) directory // unused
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


- (NSString *) _pathOfQuoteFileNamed:(NSString *) name
            translationUnitDirectory:(NSString *) directory
{
   NSString   *path;
   BOOL       found;
   BOOL       isDirectory;

   NSParameterAssert( ! [name isAbsolutePath]);

   //
   // quote filename search looks into currentDirectoryPath path first
   // we do this here
   //
   path  = [directory stringByAppendingPathComponent:name];
   found = [_fileManager fileExistsAtPath:path
                              isDirectory:&isDirectory];
   found &= ! isDirectory;

   if( _traceFlags & MulleCppTraceSearch)
      fprintf( stderr, "SEARCH \"%s\" in \"%s\" -> %s\n",
                        [name UTF8String], [path UTF8String], found ? "YES" : "NO");
   if( found)
      return( path);

   // so its relative and we need to search for it
   path = [_quoteIncludeTable objectForKey:name];
   if( ! path)
   {
      path = [self searchFileNamed:name
                        searchPath:_quoteIncludes
                        systemRoot:nil
       ignoreUntilAndIncludingPath:NULL];
      if( path)
         [_quoteIncludeTable setObject:path
                              forKey:name];
   }
   return( path);
}


- (NSString *) pathOfQuoteFileNamed:(NSString *) name
           translationUnitDirectory:(NSString *) directory
                     isSystemHeader:(BOOL *) isSystemHeader
{
   NSString   *path;
   BOOL       dummy;

   NSParameterAssert( ! [name isAbsolutePath]);

   if( ! isSystemHeader)
      isSystemHeader = &dummy;

   path = [self _pathOfQuoteFileNamed:name
             translationUnitDirectory:directory];
   if( path)
   {
      *isSystemHeader = NO;
      return( path);
   }

   return( [self pathOfLozengeFileNamed:name
               translationUnitDirectory:nil
                         isSystemHeader:isSystemHeader]);
}


/*
 * Support for include_next
 */
- (NSString *) pathOfNextLozengeFileNamed:(NSString *) name
                 translationUnitDirectory:(NSString *) directory
                          isSystemHeader:(BOOL *) isSystemHeader
{
   NSString   *path;
   BOOL       dummy;

   NSParameterAssert( ! [name isAbsolutePath]);

   if( ! isSystemHeader)
      isSystemHeader = &dummy;

   // don't cache
   path = [self searchFileNamed:name
                     searchPath:_quoteIncludes
                     systemRoot:nil
    ignoreUntilAndIncludingPath:&directory];
   if( path)
   {
      *isSystemHeader = NO;
      return( path);
   }

   path = [self searchFileNamed:name
                     searchPath:_systemIncludes
                     systemRoot:nil
    ignoreUntilAndIncludingPath:&directory];
   if( path)
      *isSystemHeader = YES;

   return( path);
}


- (NSString *) pathOfNextQuoteFileNamed:(NSString *) name
               translationUnitDirectory:(NSString *) directory
                         isSystemHeader:(BOOL *) isSystemHeader
{
   NSString   *path;
   BOOL       dummy;

   NSParameterAssert( ! [name isAbsolutePath]);

   if( ! isSystemHeader)
      isSystemHeader = &dummy;

   path = [self searchFileNamed:name
                     searchPath:_quoteIncludes
                     systemRoot:nil
    ignoreUntilAndIncludingPath:&directory];

   if( path)
   {
      *isSystemHeader = NO;
      return( path);
   }

   return( [self pathOfNextLozengeFileNamed:name
                   translationUnitDirectory:directory
                             isSystemHeader:isSystemHeader]);
}

/*
 *
 */
- (id)  openFileAtPath:(NSString *) path
          cppFileClass:(Class) cls
{
   MulleCppFile  *file;
   NSString      *directory;

   file = [cls objectWithPath:path];
   if( ! file)
      return( file);

   [file setCpp:self];
   [file setDebugLexer:[self debugLexer]];
   [file setTokenizesWhitespaceAndComments:[self tokenizesWhitespaceAndComments]];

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

   file = [self openFileAtPath:path
                  cppFileClass:[MulleCppSourceFile class]];
   if( ! file)
      [NSException raise:MulleCppFileNotFoundException
                  format:@"source file %@ not found", name];
   [file setFilename:name];
   // i think this is not too surprising
   [self setCurrentTranslationUnit:file];

   if( _traceFlags & MulleCppTraceInclude)
      fprintf( stderr, "SOURCE %s (%s)\n", [name UTF8String], [path UTF8String]);
   return( file);
}

@end
