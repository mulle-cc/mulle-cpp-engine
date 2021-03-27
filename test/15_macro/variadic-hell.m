#import <MulleCPreprocessor/MulleCPreprocessor.h>


// tests variadic stringize concat

int   main( int argc, char *argv[])
{
   MulleCppMacro                  *macro;
   MulleCpp                       *cpp;
   MulleCppToken                  *token;
   NSMutableArray                 *tokens;
   NSMutableArray                 *arguments;
   NSEnumerator                   *rover;
   MulleCppMacroTokenEnumerator   *inferior;

   cpp = [MulleCpp object];

   // #define x( b...)  b  x ## b  #b

   macro = [MulleCppMacro object];
   [macro setName:@"x"];
   [macro setFunctionMacro:YES];
   [macro addToParameters:@"b"];
   [macro makeLastParameterVariadic];

   tokens = [NSMutableArray array];

   // b
   token = [MulleCppIdentifierToken newWithObject:@"b"];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSingleSpaceToken new];
   [tokens mulleAddRetainedObject:token];

   // x ## b
   token = [MulleCppIdentifierToken newWithObject:@"x"];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSingleSpaceToken new];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSimpleToken newWithOpcode:lexer_hash_hash];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSingleSpaceToken new];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppIdentifierToken newWithObject:@"b"];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSingleSpaceToken new];
   [tokens mulleAddRetainedObject:token];

   // # b
   token = [MulleCppSimpleToken newWithOpcode:lexer_hash];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSingleSpaceToken new];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppIdentifierToken newWithObject:@"b"];
   [tokens mulleAddRetainedObject:token];

   [macro setTokens:tokens];

   [cpp defineMacro:macro];

   // now call it
   // with x( a, b, c + 2)
   // each argument is an array of tokens

   arguments = [NSMutableArray array];

   // a
   tokens = [NSMutableArray new];

   token = [MulleCppIdentifierToken newWithObject:@"a"];
   [tokens mulleAddRetainedObject:token];
   [arguments mulleAddRetainedObject:tokens];

   // b
   tokens = [NSMutableArray new];

   token = [MulleCppIdentifierToken newWithObject:@"b"];
   [tokens mulleAddRetainedObject:token];
   [arguments mulleAddRetainedObject:tokens];

   // c + 2
   tokens = [NSMutableArray new];

   token = [MulleCppIdentifierToken newWithObject:@"c"];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSingleSpaceToken new];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSimpleToken newWithOpcode:lexer_plus];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSingleSpaceToken new];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppIntegerToken newWithObject:@2];
   [tokens mulleAddRetainedObject:token];
   [arguments mulleAddRetainedObject:tokens];


   // now grab tokens from Macro
   // expect: a, b, c + 2 xa, b, c + 2 "a, b, c + 2"
   inferior = [macro tokenEnumeratorWithCpp:cpp
                                  arguments:arguments];
   rover = [[MulleCppTokenEnumerator newWithCpp:cpp] autorelease];
   [rover pushEnumerator:inferior];

   // start lexing to build the definition
   while( token = [rover nextObject])
      printf( "%s\n", [[token debugDescription] UTF8String]);

   return( 0);
}
