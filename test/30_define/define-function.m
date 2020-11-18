#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppTranslationUnit   *tu;
   MulleCppMacro             *macro;
   MulleCppToken             *token;
   MulleCpp                  *cpp;
   NSString                  *parameter;

   cpp = [MulleCpp object];
   tu  = [[[MulleCppTranslationUnit alloc] initWithCString:"#define FOO(a,b) a\\\n+b\n"] autorelease];
   [tu setCpp:cpp];

   // start lexing to build the definition
   [tu lexerLoop];

   // always an array, if count == 0 definition is empty
   macro = [cpp macroForKey:@"FOO"];
   if( ! macro)
      abort();

   printf( "parameters:\n");
   for( parameter in [macro parameters])
   {
      printf( "%s\n", [parameter UTF8String]);
   }

   printf( "tokens:\n");
   for( token in [macro tokens])
   {
      printf( "%s\n", [[token debugDescription] UTF8String]);
   }

   return( 0);
}