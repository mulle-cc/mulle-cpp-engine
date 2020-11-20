#import <MulleCPreprocessor/MulleCPreprocessor.h>


@interface Delegate : NSObject < MulleCppDelegate>
@end


@implementation Delegate

+ (void)     cpp:(MulleCpp *) cpp
 translationUnit:(MulleCppTranslationUnit *) tu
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
   [cpp setTokenizesWhitespaceAndComments:NO];

   tu = [cpp sourceFileNamed:@"source.c"];
   [cpp setDelegate:[Delegate class]];

   // start lexing to build the definition
   [tu setDebugLexer:YES];
   while( token = [tu nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   [tu checkIfStack];

   return( 0);
}
