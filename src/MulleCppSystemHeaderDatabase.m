#import "MulleCppSystemHeaderDatabase.h"

#import "import-private.h"

#import "MulleCpp.h"


@implementation MulleCppSystemHeaderDatabase

static void  parseKeyValueStringsIntoDictionary( NSString *s,
                                                 NSMutableDictionary *dictionary)
{
   NSString   *line;
   NSString   *value;
   NSString   *key;
   NSArray    *lines;
   NSArray    *components;

   lines = [s componentsSeparatedByString:@"\n"];
   for( line in lines)
   {
      components = [line componentsSeparatedByString:@":"];
      if( [components count] != 2)
         continue;

      key    = [components objectAtIndex:0];
      value  = [components objectAtIndex:1];
      [dictionary setObject:value
                     forKey:key];
   }
}


- (instancetype) initWithContentsOfDirectory:(NSString *) path
{
   NSString   *masterFile;
   NSString   *master;

   masterFile = [path stringByAppendingPathComponent:@"master"];
   master     = [NSString stringWithContentsOfFile:masterFile];
   if( ! master)
   {
      [self release];
      return( nil);
   }

   _path   = [path copy];
   _master = [NSMutableDictionary new];

   parseKeyValueStringsIntoDictionary( master, (NSMutableDictionary *) _master);

   return( self);
}


- (NSData *) openSystemHeader:(NSString *) s
{
   return( nil);
}


- (void) dealloc
{
   [_master release];
   [_path release];
   //
   // Release instance variables, that aren't properties.
   //
   //   [_others release];
   [super dealloc];  // call at end
}


@end
