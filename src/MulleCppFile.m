#import "MulleCppFile.h"

#import "import-private.h"


@implementation MulleCppFile

static struct
{
   NSMutableDictionary   *_cache;
   NSUInteger            _hits;
   NSUInteger            _total;
} Self;

+ (void) printStatisticsToFILE:(FILE *) fp
{
   fprintf( fp, "%ld files opened\n%ld file cache hits\n",
      Self._total, Self._hits);
}

static NSData   *dataOfFileAtAbsolutePath(NSString *path)
{
   NSData   *data;

   NSCParameterAssert( [path isAbsolutePath]);

   ++Self._total;
   data = [Self._cache objectForKey:path];
   if( data)
   {
      ++Self._hits;
      return( data);
   }

   data = [NSData dataWithContentsOfMappedFile:path];
   if( ! data)
      return( nil);  // shouldn't happen

   if( ! Self._cache)
      Self._cache = [NSMutableDictionary new];
   [Self._cache setObject:data
                   forKey:path];
   return( data);
}


// for tests
+ (NSData *) dataOfFileAtAbsolutePath:(NSString *) path
{
   return( dataOfFileAtAbsolutePath( path));
}


+ (void) deinitialize
{
   [Self._cache release];
}


- (instancetype) initWithData:(NSData *) data
                         path:(NSString *) path
{
   if( ! data)
   {
      [self release];
      return( nil);
   }

   self  = [self initWithData:data];
   if( self)
   {
      if( path)
      {
         _path      = [path copy];
         _directory = [[_path stringByDeletingLastPathComponent] copy];
      }
      else
         _path = @"";
   }
   return( self);
}


- (instancetype) initWithPath:(NSString *) path
{
   NSData     *data;
   NSString   *pwd;

   if( ! [path isAbsolutePath])
   {
      pwd  = [[NSFileManager defaultManager] currentDirectoryPath];
      path = [pwd stringByAppendingPathComponent:path];
   }
   data = dataOfFileAtAbsolutePath( path);
   return( [self initWithData:data
                         path:path]);
}


- (void) dealloc
{
   [_directory release];

   [super dealloc];
}


+ (instancetype) objectWithPath:(NSString *) path
{
   return( [[[self alloc] initWithPath:path] autorelease]);
}

@end
