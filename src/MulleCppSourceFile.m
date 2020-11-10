#import "MulleCppSourceFile.h"

#import "import-private.h"

#import "MulleCpp.h"


@implementation MulleCppSourceFile

- (instancetype) initWithData:(NSData *) data
{
   self = [super initWithData:data];
   if( self)
      self->_wrapperInclusionState = MulleCppWrapperInclusionPoisoned;
   return( self);
}

- (instancetype) initWithStandardInput
{
   NSData   *data;

   data = [[NSFileHandle fileHandleWithStandardInput] readDataToEndOfFile];
   return( [self initWithData:data
                         path:@"<stdin>"]);
}


- (void) setCpp:(MulleCpp *) cpp
{
   [super setCpp:cpp];
   [cpp setCurrentTranslationUnit:self];
}

@end
