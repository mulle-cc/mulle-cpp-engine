#import <MulleCPreprocessor/MulleCPreprocessor.h>


@interface Delegate : NSObject < MulleCppDelegate>
@end


@implementation Delegate

+ (void)     cpp:(MulleCpp *) cpp
 file:(MulleCppFile *) tu
 didParseWarning:(NSString *) warning
            line:(NSUInteger) line
          column:(NSUInteger) column
{
   printf( "%s:%ld:%ld: warning:%s\n",
            [[tu filename] UTF8String],
            (long) line,
            (long) column,
            [warning UTF8String]);
}

@end


int   main( int argc, char *argv[])
{
   MulleCppFile    *tu;
   MulleCppMacro   *macro;
   MulleCppToken   *token;
   MulleCpp        *cpp;

   cpp = [MulleCpp object];

   tu = [cpp sourceFileNamed:@"source.c"];
   [cpp setDelegate:(NSObject< MulleCppDelegate> *) [Delegate class]];

   // start lexing to build the definition
   NSEnumerator    *rover;

   rover = [tu tokenEnumerator];
   // start lexing to build the definition
   while( token = [rover nextTokenIgnoringWhitespaceAndComments])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
