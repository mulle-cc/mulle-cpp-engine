#import "cpp-lexer.h"

#import "import-private.h"

#import "MulleCppToken.h"
#import "NSString+LexerRanges.h"


int   lexer_skip_space_or_comment( struct lexer *l)
{
   for(;;)
   {
      _lexer_next_token( l);
      if( _lexer_is_eof( l))
         return( 1);
      if( ! _lexer_is_space_or_comment( l))
         return( 0);
   }
}


//
// The current token is ignored.
// The next tokens are skipped until "not space" or a new line
//
// return 0: whitespace and comments skipped (or none present),
//           current token is on same logical line  after space
//        1: new line or eof encountered, current token is on new line
//           can also be space
//
int   lexer_skip_space_or_comment_on_same_line( struct lexer *l)
{
   for(;;)
   {
      _lexer_next_token( l);
      if( _lexer_is_logical_line_end( l))
         return( 1);
      if( ! _lexer_is_space_or_comment( l))
         return( 0);
   }
}


// current token is ignored!
void   lexer_skip_all_on_same_line( struct lexer *l)
{
   do
      _lexer_next_token( l);
   while( ! _lexer_is_logical_line_end( l));
}


// current token is ignored!
int   lexer_identifier_on_same_line( struct lexer *l)
{
   NSString   *key;

   if( lexer_skip_space_or_comment_on_same_line( l) == 1)
      return( 1);
   if( ! _lexer_is_identifier( l))
      return( -1);
   return( 0);
}


// current token is ignored!
NSString   *lexer_identifier_as_string_on_same_line( struct lexer *l)
{
   NSString   *key;

   if( lexer_identifier_on_same_line( l) != 0)
      return( nil);

   key = [[NSString newWithLexer:l] autorelease];
   return( key);
}


// current token is ignored!
int   lexer_string_on_same_line( struct lexer *l)
{
   NSString   *key;

   if( lexer_skip_space_or_comment_on_same_line( l) == 1)
      return( 1);
   if( ! _lexer_is_string( l))
      return( -1);
   return( 0);
}


// current token is ignored!
NSString   *lexer_string_as_string_on_same_line( struct lexer *l)
{
   NSString   *key;

   if( lexer_string_on_same_line( l) != 0)
      return( nil);

   key = [[NSString newWithLexer:l] autorelease];
   return( key);
}


// tokenarray will not have undergone macro expansion though
NSMutableArray   *lexer_grab_tokenarray_in_same_line( struct lexer *l)
{
   NSMutableArray   *tokens;
   MulleCppToken    *token;

   // now grab all the remaining tokens and store them into tokens array
   tokens = [NSMutableArray array];
   // we store everything until we hit space that contains a newline
   // or eof
   while( ! _lexer_is_logical_line_end( l))
   {
      token = [MulleCppToken newWithLexer:l];
      [tokens mulleAddRetainedObject:token];
      _lexer_next_token( l);
   }
   return( tokens);
}


NSArray   *lexer_grab_tokenarray_in_same_line_no_head_or_tail_space( struct lexer *l)
{
   NSMutableArray   *tokens;
   MulleCppToken    *token;
   NSUInteger       i;
   NSUInteger       memo;

   //
   // now grab all the remaining tokens and store them into tokens array
   // but remove leading and trailing space
   //
   tokens = [NSMutableArray array];
   // we store everything until we hit space that contains a newline
   // or eof
   while( ! _lexer_is_logical_line_end( l) && _lexer_is_space_or_comment( l))
      _lexer_next_token( l);

   i    = 0;
   memo = NSNotFound;
   while( ! _lexer_is_logical_line_end( l))
   {
      if( _lexer_is_space_or_comment( l))
      {
         if( memo == NSNotFound)
            continue;
         token = [MulleCppSingleSpaceToken newWithLexer:l];
      }
      else
      {
         memo  = i;
         token = [MulleCppToken newWithLexer:l];
      }

      NSCParameterAssert( ! [token conformsToProtocol:@protocol( MulleCppReuseableToken)]);

      [tokens mulleAddRetainedObject:token];
      _lexer_next_token( l);
      ++i;
   }
   if( memo != NSNotFound && i)
      return( [tokens subarrayWithRange:NSMakeRange( 0, memo + 1)]);
   return( tokens);
}


NSString  *lexer_string_for_unexpanded_tokens_in_same_line( struct lexer *l)
{
   NSMutableString   *s;
   NSArray           *tokens;
   MulleCppToken     *token;

   s = [NSMutableString string];
   @autoreleasepool
   {
      tokens = lexer_grab_tokenarray_in_same_line( l);
      for( token in tokens)
         [s appendString:[token description]];
   }
   return( s);
}
