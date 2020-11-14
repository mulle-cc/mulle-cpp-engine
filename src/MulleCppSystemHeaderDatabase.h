#import "import.h"


// Abandoned idea as of yet
@interface MulleCppSystemHeaderDatabase : NSObject
{
   NSDictionary          *_master;
   NSString              *_path;
   NSMutableDictionary   *_datas;
   NSMutableDictionary   *_indices;
}


- (instancetype) initWithContentsOfDirectory:(NSString *) path;


@property( retain) NSMutableArray   *searchOrder;

- (NSData *) openSystemHeader:(NSString *) s;

@end
