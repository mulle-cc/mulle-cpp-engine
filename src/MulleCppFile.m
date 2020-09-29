#import "MulleCppFile.h"

#import "import-private.h"


@implementation MulleCppFile

- (instancetype) initWithData:(NSData *) data
                         path:(NSString *) path
{
   if( ! data)
   {
      fprintf( stderr, "file \"%s\" not found\n", path ? [path UTF8String] : "???");
      [self release];
      return( nil);
   }

   _path = path ? [path copy] : @"";
   _data = [data copy];

   return( self);
}


- (instancetype) initWithPath:(NSString *) path
{
   NSData   *data;

   data = [NSData dataWithContentsOfMappedFile:path];
   return( [self initWithData:data
                         path:path]);
}


+ (instancetype) objectWithPath:(NSString *) path
{
   return( [[[self alloc] initWithPath:path] autorelease]);
}


- (void) dealloc
{
   [_data release];
   [super dealloc];  // call at end
}


- (NSData *) data
{
   return( _data);
}

@end
