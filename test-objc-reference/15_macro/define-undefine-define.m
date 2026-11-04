#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppMacro   *macro;
   MulleCppMacro   *found;
   MulleCpp        *cpp;

   cpp = [MulleCpp object];

   macro = [cpp macroForKey:@"FOO"];
   if( macro)
      return( 1);

   macro = [MulleCppMacro object];
   [macro setName:@"whatever"];

   [cpp setMacro:macro
         forKey:@"FOO"];

   found = [cpp macroForKey:@"FOO"];
   if( ! found)
      return( 2);

   [cpp removeMacroForKey:@"FOO"];
   found = [cpp macroForKey:@"FOO"];
   if( found)
      return( 3);

   macro = [MulleCppMacro new];
   [cpp setRetainedMacro:macro
                  forKey:@"FOO"];
   found = [cpp macroForKey:@"FOO"];
   if( ! found)
      return( 4);

   return( 0);
}
