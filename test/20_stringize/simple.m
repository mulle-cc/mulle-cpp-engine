#import <MulleCPreprocessor/MulleCPreprocessor.h>


// tests variadic stringize concat
static void   test( MulleCpp *cpp, MulleCppMacro *macro, NSArray *tokens)
{
   NSMutableArray                *arguments;
   NSEnumerator                  *rover;
   MulleCppToken                 *token;
   MulleCppMacroTokenEnumerator  *inferior;

   arguments = [NSArray arrayWithObject:tokens];

   // now grab tokens from Macro
   inferior = [macro tokenEnumeratorWithCpp:cpp
                                  arguments:arguments];
   rover = [[MulleCppTokenEnumerator newWithCpp:cpp] autorelease];
   [rover pushEnumerator:inferior];

   // start lexing to build the definition
   while( token = [rover nextObject])
      printf( "%s (%s)\n", [[token debugDescription] UTF8String],
                           [[token description] UTF8String]);
}


int   main( int argc, char *argv[])
{
   MulleCppMacro    *macro;
   MulleCpp         *cpp;
   MulleCppToken    *token;
   MulleCppToken    *stringToken;
   MulleCppToken    *stringToken2;
   MulleCppToken    *identifierToken;
   MulleCppToken    *identifier2Token;
   MulleCppToken    *integerToken;
   MulleCppToken    *spaceToken;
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

   // #define x( a)  #a
   macro = [MulleCppMacro object];
   [macro setName:@"x"];
   [macro setFunctionMacro:YES];
   [macro addToParameters:@"a"];

   tokens = [NSMutableArray array];


   // # a
   token = [MulleCppSimpleToken newWithOpcode:lexer_hash];
   [tokens mulleAddRetainedObject:token];
   token = [MulleCppIdentifierToken newWithObject:@"a"];
   [tokens mulleAddRetainedObject:token];

   [macro setTokens:tokens];
   [cpp defineMacro:macro];

   spaceToken = [[MulleCppGenericToken newWithObject:@"  "
                                              code:lexer_whitespace] autorelease];

   // now call it
   // with x( vfl)

   stringToken = [[MulleCppStringToken newWithObject:@"VfL"] autorelease];
   test( cpp, macro, @[]);

   stringToken = [[MulleCppStringToken newWithObject:@"VfL"] autorelease];
   test( cpp, macro, @[ stringToken]);

   stringToken2 = [[MulleCppStringToken newWithObject:@"1848"] autorelease];
   test( cpp, macro, @[ stringToken2]);

   identifierToken = [[MulleCppIdentifierToken newWithObject:@"Bochum"] autorelease];
   test( cpp, macro, @[ identifierToken]);

   identifier2Token = [[MulleCppIdentifierToken newWithObject:@"FOO"] autorelease];
   test( cpp, macro, @[ identifier2Token]);

   integerToken = [[MulleCppIntegerToken newWithObject:@1848] autorelease];
   test( cpp, macro, @[ integerToken]);

   return( 0);
}
