#import "MulleCppFile.h"

#import "import-private.h"

#import "MulleCppFileTokenEnumerator.h"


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
   Self._cache = nil;
}


/*
 *
 */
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


+ (instancetype) objectWithPath:(NSString *) path
{
   return( [[[self alloc] initWithPath:path] autorelease]);
}



- (instancetype) initWithData:(NSData *) data
{
   if( ! data)
      return( nil);

   _data = [data retain];

   return( self);
}


- (instancetype) initWithUTF8Data:(struct mulle_utf8data) data
{
   _data = [[NSData alloc] initWithBytes:data.characters
                                  length:data.length];
   return( self);
}


- (instancetype) initWithCString:(char *) s
{
   if( ! s)
      return( nil);

   _data = [[NSData alloc] initWithBytes:s
                                  length:strlen( s)];
   return( self);
}


- (instancetype) initWithString:(NSString *) s;
{
   NSData   *data;

   data = [s dataUsingEncoding:NSUTF8StringEncoding];
   return( [self initWithData:data]);
}


- (void) dealloc
{
   [_directory release];
   [_wrapperInclusionKey release];
   [_data release];

   [super dealloc];
}


//
// only valid after file inclusion is done
//
- (NSString *) wrapperInclusionKey
{
   return( _wrapperInclusionState == MulleCppWrapperInclusionEndifSeen ?
            _wrapperInclusionKey : nil);
}


- (void) setWrapperInclusionState:(enum MulleCppWrapperInclusionState) state
{
#ifdef TRACE_STATE
   fprintf( stderr, "WRAPPER %d -> %d\n", self->_wrapperInclusionState, state);
#endif
   self->_wrapperInclusionState = state;
}


- (void) poisonWrapperInclusionIfOutsideIfndef
{
   // matches: MulleCppWrapperInclusionIfndefSeen
   //          MulleCppWrapperInclusionDefineSeen
   //          MulleCppWrapperInclusionPoisoned
   if( ! (self->_wrapperInclusionState & 0x1))
      [self setWrapperInclusionState:MulleCppWrapperInclusionPoisoned];
}



- (NSEnumerator *) tokenEnumerator
{
   MulleCppFileTokenEnumerator   *rover;

   rover = [[MulleCppFileTokenEnumerator newWithFile:self] autorelease];
   return( rover);
}


- (NSData *) data
{
   return( _data);
}
@end
