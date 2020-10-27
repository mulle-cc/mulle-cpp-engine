#import "MulleCppSourceFile.h"

#import "import-private.h"


@implementation MulleCppSourceFile


- (instancetype) initWithStandardInput
{
   NSData   *data;

   data = [[NSFileHandle fileHandleWithStandardInput] readDataToEndOfFile];
   return( [self initWithData:data
                         path:@"<stdin>"]);
}

@end
