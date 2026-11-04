#import <MulleCPreprocessor/MulleCPreprocessor.h>


int   main( int argc, char *argv[])
{
   MulleCppToken  *token;

   token = [MulleCppSingleNewlineToken new];
   [token release];

   return( 0);
}