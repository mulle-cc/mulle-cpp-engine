#import "MulleCpp+Lexer.h"

#import "MulleCppTokenFile.h"

#import "import-private.h"



@implementation MulleCpp( Lexer)

#if 0
- (int) lexSourceFile:(MulleCppSourceFile *) file
{
   int            rval;
   NSData         *data;

   data = [file data];
   [self initWithData:data];
   [self lexerLoop];
   return( rval);
}


- (int) lexSourceFile:(MulleCppSourceFile *) file
            tokenFile:(MulleCppTokenFile *) tokenFile
{
   int      rval;
   NSData   *data;

   if( ! tokenFile)
      return( [self lexSourceFile:file]);

   data = [file data];
   self = [self initWithData:data];
   rval = lexer_file_readloop( [tokenFile lexerFile], &_lexer);
   return( rval);
}


- (int) lexSourceFile:(MulleCppSourceFile *) file
  outputTokenFilePath:(NSString *) path
{
   struct lexer_filecomposer  composer;
   ptrdiff_t                  source_size;
   int                        type;
   int                        rval;
   struct lexer               lexer;
   char                       *filename;
   NSData                     *data;

   data        = [file data];
   self        = [self initWithData:data];
   source_size = _lexer.file_end - _lexer.file_start;

   type= 32;
   if( source_size < 0x10000)
      type = 16;
   else
      if( source_size >= 0x100000000L)
         type = 64;

   _lexer_filecomposer_init( &composer, source_size / 4, type, NULL);
   rval = lexer_filecomposer_loop( &composer, &lexer);
   if( ! rval)
   {
      filename = (char *) [[NSFileManager defaultManager] fileSystemRepresentationWithPath:path];

      rval = lexer_filecomposer_write( &composer, filename);
   }
   lexer_filecomposer_done( &composer);

   return( rval);
}
#endif

@end
