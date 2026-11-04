#import "MulleCppSourceFile.h"

#import "import-private.h"

#import "MulleCpp.h"
#import "MulleCppTokenEnumerator.h"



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


- (NSEnumerator *) tokenEnumerator
{
   MulleCppTokenEnumerator          *rover;
   MulleCppInferiorTokenEnumerator  *tu;
   MulleCpp                         *cpp;

   tu  = (MulleCppInferiorTokenEnumerator *) [super tokenEnumerator];  // get TU enumerator for sourceFile
   NSParameterAssert( [tu isKindOfClass:[MulleCppInferiorTokenEnumerator class]]);

   cpp = [tu cpp];
   NSParameterAssert( cpp);

   // create the root tokenEnumerator as we are the sourceFile
   rover = [[MulleCppTokenEnumerator newWithCpp:cpp] autorelease];
   [rover pushEnumerator:tu];
   return( rover);
}


- (void) lexerLoop
{
   [[self tokenEnumerator] allObjects];
}

@end
