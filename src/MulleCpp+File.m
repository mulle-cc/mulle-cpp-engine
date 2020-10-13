#import "MulleCpp+File.h"

#import "import-private.h"

#import "MulleCppFile.h"


@implementation MulleCpp ( File)

- (MulleCppFile *) sourceFileNamed:(NSString *) string;
{
   MulleCppFile  *file;

   file = [MulleCppFile objectWithPath:string];
   [file setCpp:self];
   return( file);
}

// this is used for ""
- (MulleCppFile *) includeFileNamed:(NSString *) string
{
   MulleCppFile  *file;

   file = [MulleCppFile objectWithPath:string];
   [file setCpp:self];
   return( file);
}


// this is used for <>
- (MulleCppFile *) systemIncludeFileNamed:(NSString *) string
{
   MulleCppFile  *file;

   file = [MulleCppFile objectWithPath:string];
   [file setCpp:self];
   return( file);
}

@end
