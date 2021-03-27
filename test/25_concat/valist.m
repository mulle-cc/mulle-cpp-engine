#import <MulleCPreprocessor/MulleCPreprocessor.h>


// tests variadic stringize concat
static void   test( MulleCpp *cpp, MulleCppMacro *macro, NSArray *tokens)
{
   NSMutableArray                *arguments;
   NSEnumerator                  *rover;
   MulleCppToken                 *token;
   MulleCppMacroTokenEnumerator  *inferior;

   arguments = [NSMutableArray array];
   for( token in tokens)
      [arguments addObject:[NSArray arrayWithObject:token]];

   // now grab tokens from Macro
   inferior = [macro tokenEnumeratorWithCpp:cpp
                                  arguments:arguments];
   rover = [[MulleCppTokenEnumerator newWithCpp:cpp] autorelease];
   [rover pushEnumerator:inferior];

   // start lexing to build the definition
   while( token = [rover nextObject])
      printf( "%s (%s)\n", [[token debugDescription] UTF8String],
                           [[token description] UTF8String]);
   printf( "\n");
}


int   main( int argc, char *argv[])
{
   MulleCppMacro    *macro;
   MulleCpp         *cpp;
   MulleCppToken    *token;
   MulleCppToken    *identifierToken;
   MulleCppToken    *integerToken;
   MulleCppToken    *spaceToken;
   MulleCppToken    *commaToken;
   NSMutableArray   *tokens;

   cpp = [MulleCpp object];

   // #define FOO  foo
   macro = [MulleCppMacro object];
   [macro setName:@"FOO"];

   tokens = [NSMutableArray array];
   token = [MulleCppIdentifierToken newWithObject:@"foo"];
   [tokens mulleAddRetainedObject:token];

   [macro setTokens:tokens];
   [cpp defineMacro:macro];

   // #define x( a, b)  a ## b
   macro = [MulleCppMacro object];
   [macro setName:@"x"];
   [macro setFunctionMacro:YES];
   [macro addToParameters:@"a"];
   [macro addToParameters:@"b"];
   [macro makeLastParameterVariadic];

   tokens = [NSMutableArray array];

   // a, ## b // should remove comma if b is empty
   token = [MulleCppIdentifierToken newWithObject:@"a"];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSimpleToken newWithOpcode:lexer_comma];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppSimpleToken newWithOpcode:lexer_hash_hash];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppIdentifierToken newWithObject:@"b"];
   [tokens mulleAddRetainedObject:token];

   [macro setTokens:tokens];
   [cpp defineMacro:macro];

   // now call it
   // with x( vfl)

   identifierToken = [[MulleCppIdentifierToken newWithObject:@"Bochum"] autorelease];
   integerToken    = [[MulleCppIntegerToken newWithObject:@1848] autorelease];
   spaceToken      = [MulleCppSingleSpaceToken object];

   test( cpp, macro, @[ identifierToken ]);
   test( cpp, macro, @[ identifierToken, integerToken]);

   return( 0);
}
