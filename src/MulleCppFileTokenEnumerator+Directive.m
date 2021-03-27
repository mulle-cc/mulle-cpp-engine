#import "MulleCppFileTokenEnumerator+Directive.h"

#import "import-private.h"

#import "MulleCpp.h"
#import "MulleCpp+File.h"
#import "MulleCppFile.h"
#import "MulleCppHeaderFile.h"
#import "MulleCppMacro.h"
#import "MulleCppSourceFile.h"
#import "MulleCppToken.h"
#import "MulleCppExpressionEvaluator.h"
#import "MulleCppFile+Include.h"
#import "MulleCppFileTokenEnumerator+Pragma.h"
#import "NSString+LexerRanges.h"
#import "NSException+MulleCpp.h"
#import "cpp-lexer.h"


#ifdef DEBUG
# define TRACE_IF
# define TRACE_DIRECTIVE
# define TRACE_IGNORE
# define TRACE_STATE
#endif



//
// Each directive handler (except #else and #endif) must check for
// self->_ignoring. If not 0, skip all tokens on the same line and return
// cpp_directive_continue.
// This is necessary to properly implement #if #else #endif
//
@implementation MulleCppFileTokenEnumerator ( Directive)


static inline void   setWrapperInclusionState( MulleCppFileTokenEnumerator *self,
                                               enum MulleCppWrapperInclusionState state)
{
#ifdef TRACE_STATE
   fprintf( stderr, "WRAPPER %d -> %d\n", self->_wrapperInclusionState, state);
#endif
   self->_wrapperInclusionState = state;
   [self->_file setWrapperInclusionState:state];
}


static inline void   poisonWrapperInclusionIfOutsideIfndef( MulleCppFileTokenEnumerator *self)
{
   // matches: MulleCppWrapperInclusionIfndefSeen
   //          MulleCppWrapperInclusionDefineSeen
   //          MulleCppWrapperInclusionPoisoned
   if( ! (self->_wrapperInclusionState & 0x1))
      setWrapperInclusionState( self, MulleCppWrapperInclusionPoisoned);
}


static inline void   incrementIgnore( MulleCppFileTokenEnumerator *self)
{
#ifdef TRACE_IGNORE
      fprintf( stderr, "IF IGNORE %ld -> %ld,\n",
                       self->_ignoring,
                       self->_ignoring + 1);
#endif
   ++self->_ignoring;
}


static inline void   decrementIgnore( MulleCppFileTokenEnumerator *self)
{
#ifdef TRACE_IGNORE
      fprintf( stderr, "IF IGNORE %ld -> %ld,\n",
                       self->_ignoring,
                       self->_ignoring - 1);
#endif
   assert( self->_ignoring);
   --self->_ignoring;
}


static NSInteger   _evaluate_expression_line( MulleCppFileTokenEnumerator *self,
                                              char *if_elif)
{
   MulleCppToken          *token;
   NSArray                *tokens;
   enum MulleCppIfState   state;
   NSEnumerator           *rover;
   NSInteger              result;

   if( lexer_skip_space_or_comment_on_same_line( &self->_lexer) == 1)
      [NSException raise:MulleCppSyntaxException
                  format:@"missing expression after #%s", if_elif];

   @autoreleasepool
   {
      //
      // we can't macro expand them here, because otherwise we would lose
      // the defined X, we can't resolve the X yet
      //
      tokens = lexer_grab_tokenarray_in_same_line_no_head_or_tail_space( &self->_lexer);
      result = [MulleCppExpressionEvaluator evaluateIntegerExpressionTokens:tokens
                                                                        cpp:self->_cpp];
   }

   return( result);
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveIf( MulleCppFileTokenEnumerator *self)
{
   //uintptr_t    line;
   MulleCppIf   *ifMemo;
   NSInteger    result;

   if( self->_ignoring)
   {
      incrementIgnore( self);       // up ignore depth
      return( cpp_directive_continue);
   }

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE if\n");
#endif
   // line   = _lexer_get_start_line( &self->_lexer);
   result = _evaluate_expression_line( self, "if");

   assert( self->_directiveLine);
   ifMemo = [MulleCppIf newWithLine:self->_directiveLine];
   [self pushRetainedIf:ifMemo];

   if( result)
      [ifMemo setState:MulleCppIfNoticing];
   else
      incrementIgnore( self);

   poisonWrapperInclusionIfOutsideIfndef( self);

   return( cpp_directive_continue);
}


static NSString   *_handle_ifdef( MulleCppFileTokenEnumerator *self,
                                  BOOL invert,
                                  char *directive)
{
   BOOL                   isDefined;
   enum MulleCppIfState   state;
   MulleCppIf             *ifMemo;
   NSString               *key;

   // handle defined( x) and then move to handle_if_common
   // we are past ^ '#' "define"
   // parse <whitespace|lexer_multiline_comment><identifier>
   key = lexer_identifier_as_string_on_same_line( &self->_lexer);
   if( ! key)
      [NSException raise:MulleCppSyntaxException
                  format:@"missing identifier for #%s", directive];

   isDefined = [self->_cpp macroForKey:key] != nil;
   state     = (isDefined ^ invert) ? MulleCppIfNoticing : MulleCppIfSleeping;

   ifMemo = [MulleCppIf newWithLine:self->_directiveLine];
   [ifMemo setState:state];
   [self pushRetainedIf:ifMemo];  // keep decoding

   if( state == MulleCppIfSleeping)
      incrementIgnore( self);

   // scoop up space until newline, complain if not newline
   if( lexer_skip_space_or_comment_on_same_line( &self->_lexer) == 0)
   {
      [NSException raise:MulleCppSyntaxException
                  format:@"unexpected input after #%s key", directive];
   }
   return( key);
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveIfdef( MulleCppFileTokenEnumerator *self)
{
   if( self->_ignoring)
   {
      incrementIgnore( self);
      return( cpp_directive_continue);
   }

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE ifdef\n");
#endif

   _handle_ifdef( self, NO, "ifdef");

   poisonWrapperInclusionIfOutsideIfndef( self);

   return( cpp_directive_continue);
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveIfndef( MulleCppFileTokenEnumerator *self)
{
   NSString   *key;

   if( self->_ignoring)
   {
      incrementIgnore( self);
      return( cpp_directive_continue);
   }

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE ifndef\n");
#endif

   // handle ! defined( x) and then move to handle_if_common
   key = _handle_ifdef( self, YES, "ifndef");
   if( self->_wrapperInclusionState == MulleCppWrapperInclusionUnknown)
   {
      setWrapperInclusionState( self, MulleCppWrapperInclusionIfndefSeen);
      assert( ! [self->_file wrapperInclusionKey]);
      [self->_file setWrapperInclusionKey:key];
   }
   else
      if( self->_wrapperInclusionState == MulleCppWrapperInclusionEndifSeen)
         setWrapperInclusionState( self, MulleCppWrapperInclusionPoisoned);

   return( cpp_directive_continue);
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveElse( MulleCppFileTokenEnumerator *self)
{
   MulleCppIf   *ifMemo;

   // no poison detection, because can't be outside of an #if

   if( self->_ignoring > 1)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE else\n");
#endif

   ifMemo = [self peekIf];
   switch( [ifMemo state])
   {
   default :
      [NSException raise:MulleCppSyntaxException
                  format:@"#else without matching #if"];

   case MulleCppIfIgnoring :
      return( cpp_directive_continue);

   case MulleCppIfNoticing :
      incrementIgnore( self);;
      [ifMemo setState:MulleCppIfIgnoring];
      break;

   case MulleCppIfSleeping :
      decrementIgnore( self);;
      [ifMemo setState:MulleCppIfNoticing];
   }

   if( lexer_skip_space_or_comment_on_same_line( &self->_lexer) == 0)
      [NSException raise:MulleCppSyntaxException
                  format:@"unexpected input after #else"];
   return( cpp_directive_continue);
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveElif( MulleCppFileTokenEnumerator *self)
{
   enum MulleCppIfState   state;
   MulleCppIf             *ifMemo;
   MulleCppToken          *token;
   NSArray                *tokens;
   NSEnumerator           *rover;
   NSInteger              result;
   NSUInteger             line;

   // no poison detection, because can't be outside of an #if
   if( self->_ignoring > 1)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE elif\n");
#endif

   ifMemo = [self peekIf];
   switch( [ifMemo state])
   {
   default :
      [NSException raise:MulleCppSyntaxException
                  format:@"#elif without matching #if"];

   case MulleCppIfIgnoring :
      return( cpp_directive_continue);

   case MulleCppIfNoticing :
      incrementIgnore( self);
      [ifMemo setState:MulleCppIfIgnoring];
      lexer_skip_all_on_same_line( &self->_lexer);
      return( cpp_directive_continue);

   case MulleCppIfSleeping :
      decrementIgnore( self);
      result = _evaluate_expression_line( self, "elif");
      if( result)
         [ifMemo setState:MulleCppIfNoticing];
      else
         incrementIgnore( self);
      return( cpp_directive_continue);
   }
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveEndif( MulleCppFileTokenEnumerator *self)
{
   MulleCppIf   *ifMemo;

   if( self->_ignoring > 1)
   {
      decrementIgnore( self);
      return( cpp_directive_continue);
   }

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE endif\n");
#endif

   ifMemo = [self popIf];
   if( ! ifMemo)
      [NSException raise:MulleCppSyntaxException
                  format:@"#endif without matching #if"];
   if( [ifMemo state] != MulleCppIfNoticing)
      decrementIgnore( self);

   // scoop up space until newline, complain if not newline
   if( lexer_skip_space_or_comment_on_same_line( &self->_lexer) == 0)
   {
      [NSException raise:MulleCppSyntaxException
                  format:@"unexpected input after #endif"];
   }

   // top level #endif, is this the one for our #ifdef ?
   if( self->_ignoring == 0)
   {
      if( self->_wrapperInclusionState == MulleCppWrapperInclusionDefineSeen)
         setWrapperInclusionState( self, MulleCppWrapperInclusionEndifSeen);
   }
   return( cpp_directive_continue);
}

//
// special case #define( ...) and #define( X, ...)
// we don't handle #define( X...) (don't we ?)
// https://gcc.gnu.org/onlinedocs/cpp/Variadic-Macros.html
//
enum mulle_cpp_directive_rval
   MulleCppDirectiveDefine( MulleCppFileTokenEnumerator *self)
{
   BOOL            commaOK;
   MulleCppMacro   *macro;
   MulleCppToken   *token;
   MulleCppFile    *tu;
   NSArray         *tokens;
   NSString        *key;
   NSString        *parameterName;

   if( self->_ignoring)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE define\n");
#endif
   assert( self->_cpp);

   // we are past ^ '#' "define"
   // parse <whitespace|lexer_multiline_comment><identifier>
   key = lexer_identifier_as_string_on_same_line( &self->_lexer);
   if( ! key)
      [NSException raise:MulleCppSyntaxException
                  format:@"missing identifier for #define"];

   if( [self->_cpp macroForKey:key])
      [NSException raise:MulleCppSyntaxException
                  format:@"key %@ already defined", key];

   macro = [[MulleCppMacro new] autorelease];
   [macro setName:key];
   [macro setFilename:[self->_file filename]];
   [macro setDirectory:[self->_file directory]];
   [macro setLine:[self line]];

   //
   // parse  #define X(a,b) as '(' <identifier> ',' ...) <identifier>
   // or  #define X
   //
   _lexer_next_token( &self->_lexer);
   if( _lexer_get_code( &self->_lexer) == lexer_parenthesis_l)
   {
      [macro setFunctionMacro:YES];
      for(;;)
      {
         parameterName = lexer_identifier_as_string_on_same_line( &self->_lexer);
         if( ! parameterName)
         {
            switch( _lexer_get_code( &self->_lexer))
            {
            case lexer_parenthesis_r :
               goto done;

            case lexer_ellipsis :
               [macro setVariadic:YES];
               goto finish;

            default :
               [NSException raise:MulleCppSyntaxException
                           format:@"')' or identifier expected in macro "
                                   "parameters"];
            }
         }
         else
            [macro addToParameters:parameterName];

         // skip parameter token, if next token is a ',' redo the loop
         if( lexer_skip_space_or_comment_on_same_line( &self->_lexer))
            [NSException raise:MulleCppSyntaxException
                        format:@"')' or identifier expected in macro "
                                "parameters"];

         switch( _lexer_get_code( &self->_lexer))
         {
         case lexer_comma :
            continue;

         case lexer_ellipsis :
            [macro makeLastParameterVariadic];
            goto finish;

         default :
            goto done;
         }
      }

finish:
      if( lexer_skip_space_or_comment_on_same_line( &self->_lexer))
         [NSException raise:MulleCppSyntaxException
                     format:@"')' expected after macro parameters"];
done:
      if( _lexer_get_code( &self->_lexer) != lexer_parenthesis_r)
         [NSException raise:MulleCppSyntaxException
                     format:@"')' or identifier expected in macro parameters"];
      _lexer_next_token( &self->_lexer);
   }

   tokens = lexer_grab_tokenarray_in_same_line_no_head_or_tail_space( &self->_lexer);
   [macro setTokens:tokens];
   [self->_cpp setMacro:macro
                 forKey:key];

   if( self->_wrapperInclusionState == MulleCppWrapperInclusionIfndefSeen &&
      [key isEqualToString:[self->_file wrapperInclusionKey]])
   {
      setWrapperInclusionState( self, MulleCppWrapperInclusionDefineSeen);
   }
   else
   {
      if( self->_wrapperInclusionState == MulleCppWrapperInclusionEndifSeen)
         setWrapperInclusionState( self, MulleCppWrapperInclusionPoisoned);
   }
   return( cpp_directive_continue);
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveUndef( MulleCppFileTokenEnumerator *self)
{
   NSString     *key;
   BOOL         isDefined;
   MulleCppIf   *ifMemo;

   poisonWrapperInclusionIfOutsideIfndef( self);

   if( self->_ignoring)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE undef\n");
#endif
   // parse <whitespace|lexer_multiline_comment><identifier>
   key = lexer_identifier_as_string_on_same_line( &self->_lexer);
   if( ! key)
      [NSException raise:MulleCppSyntaxException
                  format:@"missing identifier for #undef"];

   [self->_cpp removeMacroForKey:key];

   // scoop up space until newline, complain if not newline
   if( lexer_skip_space_or_comment_on_same_line( &self->_lexer) == 0)
   {
      [NSException raise:MulleCppSyntaxException
                  format:@"unexpected input after #undef"];
   }
   return( cpp_directive_continue);
}


enum include_type
{
   is_normal,
   is_import,
   is_next
};

static enum mulle_cpp_directive_rval
   _handle_include_import_next( MulleCppFileTokenEnumerator *self,
                                char *directive,
                                enum include_type includetype)
{
   NSString                      *filename;
   MulleCppFileTokenEnumerator   *rover;
   MulleCppHeaderFile            *includeFile;
   int                           rval;
   lexer_code_t                  code;

   assert( includetype >= is_normal && includetype <= is_next);

   if( self->_ignoring)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE %s\n", directive);
#endif
   // skip whitepace, grab include filename without interpreting backslashes
   // https://gcc.gnu.org/onlinedocs/cpp/Include-Syntax.html
   _lexer_set_keeps_string_backslash( &self->_lexer, 1);
   _lexer_set_parses_lozenge_string( &self->_lexer, 1);
   {
      rval = lexer_skip_space_or_comment_on_same_line( &self->_lexer);
   }
   _lexer_set_keeps_string_backslash( &self->_lexer, 0);
   _lexer_set_parses_lozenge_string( &self->_lexer, 0);

   if( rval)
      [NSException raise:MulleCppSyntaxException
                  format:@"expected filename after #%s", directive];

   code = _lexer_get_code( &self->_lexer);
   switch( code)
   {
   case lexer_lozenge_string   :
   case lexer_string           :
      filename = [[NSString newWithLexer:&self->_lexer] autorelease];
      break;

   default :
      [NSException raise:MulleCppSyntaxException
                  format:@"expected filename missing"];
   }

   // dial to and past newline here before jumping into next file
   if( ! lexer_skip_space_or_comment_on_same_line( &self->_lexer))
      [NSException raise:MulleCppSyntaxException
                  format:@"unexpected input after filename"];

   assert( [self cpp]);

   if( code == lexer_lozenge_string)
   {
      switch( includetype)
      {
      case is_import : includeFile = [self->_file importLozengeFileNamed:filename]; break;
      case is_normal : includeFile = [self->_file includeLozengeFileNamed:filename]; break;
      case is_next   : includeFile = [self->_file includeNextLozengeFileNamed:filename]; break;
      }
   }
   else
   {
      switch( includetype)
      {
      case is_import : includeFile = [self->_file importQuoteFileNamed:filename]; break;
      case is_normal : includeFile = [self->_file includeQuoteFileNamed:filename]; break;
      case is_next   : includeFile = [self->_file includeNextQuoteFileNamed:filename]; break;
      }
   }

   // an #include or #import can not happen in a macro, so the _tokenRover
   // should be nil
   poisonWrapperInclusionIfOutsideIfndef( self);

   if( ! includeFile)
      return( cpp_directive_continue);

   // push new translation unit!!
   if( [self->_file isSystemHeader])
      [includeFile setSystemHeader:YES];

   // will be cleared in tokenEnumeratorDidPop:
   self->_includeLine = self->_directiveLine;
   [self->_cpp file:self->_file
    willIncludeFile:includeFile];

   rover = (MulleCppFileTokenEnumerator *) [includeFile tokenEnumerator];
   [[self rootEnumerator] pushEnumerator:rover];
   [self->_cpp setCurrentFileTokenEnumerator:rover];

   return( cpp_directive_next_rover);
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveInclude( MulleCppFileTokenEnumerator *self)
{
   return( _handle_include_import_next( self, "include", is_normal)) ;
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveIncludeNext( MulleCppFileTokenEnumerator *self)
{
   return( _handle_include_import_next( self, "include_next", is_next)) ;
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveImport( MulleCppFileTokenEnumerator *self)
{
   return( _handle_include_import_next( self, "import", is_import)) ;
}


// https://gcc.gnu.org/onlinedocs/cpp/Line-Control.html
enum mulle_cpp_directive_rval
   MulleCppDirectiveLine( MulleCppFileTokenEnumerator *self)
{
   MulleCppIf                *ifMemo;
   MulleCppToken             *integerToken;
   MulleCppToken             *filenameToken;
   MulleCppToken             *junkToken;
   NSArray                   *tokens;
   enum MulleCppIfState      state;
   NSString                  *filename;
   NSNumber                  *lineNr;
   NSUInteger                line;
   MulleCppTokenEnumerator   *rover;
// This doesn't poison, as its essentially whitespace

   if( self->_ignoring)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE line\n");
#endif

   line = _lexer_get_start_line( &self->_lexer);
   // #line is macro expanded
   if( lexer_skip_space_or_comment_on_same_line( &self->_lexer) == 1)
      [NSException raise:MulleCppSyntaxException
                  format:@"missing linenumber after #line"];

   @autoreleasepool
   {
      tokens = lexer_grab_tokenarray_in_same_line_no_head_or_tail_space( &self->_lexer);

      // want expanded tokens, so set up new tokenEnumerator
      rover = [[MulleCppTokenEnumerator new] autorelease];
      [rover setReuseTokens:[self reuseTokens]];
      [rover pushEnumerator:[tokens objectEnumerator]];
      [rover setCpp:self->_cpp];

      integerToken = [rover nextObject];
      do
         filenameToken = [rover nextObject];
      while( [filenameToken isSpace]);
      do
         junkToken = [rover nextObject];
      while( [junkToken isSpace]);

      if( junkToken)
         [NSException raise:MulleCppSyntaxException
                     format:@"unexpected input at end of #line"];
      if( [integerToken tokenCode] != lexer_integer)
         [NSException raise:MulleCppSyntaxException
                     format:@"missing linenumber after #line"];
      if( filenameToken && [filenameToken tokenCode] != lexer_string)
         [NSException raise:MulleCppSyntaxException
                     format:@"expected a string for filename #line"];

      line = [[integerToken object] unsignedIntegerValue];
      _lexer_set_current_line( &self->_lexer, line);

      filename = [filenameToken object];
      if( filename)
         [self->_file setFilename:filename];
   }
   return( cpp_directive_next_token);
}


//
// https://gcc.gnu.org/onlinedocs/cpp/Diagnostics.html
// Neither ‘#error’ nor ‘#warning’ macro-expands its argument. Internal whitespace sequences
// are each replaced with a single space. (This is actually not true it seems)
// The line must consist of complete tokens.
//
enum mulle_cpp_directive_rval
   MulleCppDirectiveError( MulleCppFileTokenEnumerator *self)
{
   NSString     *text;
   NSUInteger   line;

   if( self->_ignoring)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE error\n");
#endif

   line = _lexer_get_start_line( &self->_lexer);

   // consume error
   _lexer_next_token( &self->_lexer);

   text = lexer_string_for_unexpanded_tokens_in_same_line( &self->_lexer);
   poisonWrapperInclusionIfOutsideIfndef( self);

   [NSException raise:MulleCppErrorDirectiveException
                format:@"%@:%ld: %@", [[self file] filename], (long) line, text];

   return( cpp_directive_continue);
}


enum mulle_cpp_directive_rval
   MulleCppDirectiveWarning( MulleCppFileTokenEnumerator *self )
{
   NSString     *text;
   NSUInteger   line;

  if( self->_ignoring)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE warning\n");
#endif
   line = _lexer_get_start_line( &self->_lexer);

   // consume warning
   _lexer_next_token( &self->_lexer);

   text = lexer_string_for_unexpanded_tokens_in_same_line( &self->_lexer);
   [[self cpp] file:self->_file
    didParseWarning:text
               line:line
             column:1];

   poisonWrapperInclusionIfOutsideIfndef( self);

   return( cpp_directive_continue);
}


static enum mulle_cpp_directive_rval
   handle_unknown( MulleCppFileTokenEnumerator *self)
{
   mulle_utf8_t         buf[ 64];
   size_t               length;
   struct lexer_token   *t;

   if( self->_ignoring)
      return( cpp_directive_continue);

#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE unknown\n");
#endif
   t      = _lexer_get_token( &self->_lexer);
   length = _lexer_token_get_bytes( t, buf, sizeof( buf));
   [NSException raise:MulleCppSyntaxException
               format:@"unknown directive \"%.*s%s\"",
                  (int) length, (char *) buf, length == sizeof(buf)
                                                ? "..."
                                                : ""];

   poisonWrapperInclusionIfOutsideIfndef( self);

   return( cpp_directive_continue);
}


//
// https://gcc.gnu.org/onlinedocs/cpp/Preprocessor-Output.html#Preprocessor-Output
// Some directives may be duplicated in the output of the preprocessor. These are ‘#ident’ ...
// OK maybe should do something, but we just ignore it
//
static enum mulle_cpp_directive_rval
   ignore_directive( MulleCppFileTokenEnumerator *self)
{
#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE <ignored>\n");
#endif
   lexer_skip_all_on_same_line( &self->_lexer);
   return( cpp_directive_continue);
}


enum mulle_cpp_directive_rval
   _mulle_cpp_handle_implicit_line( MulleCppFileTokenEnumerator *self)
{
   // the current token is the linenumber, but we are already passed
   // '#', we can't send the integer as is though
   // convert it tp
#ifdef TRACE_DIRECTIVE
   fprintf( stderr, "DIRECTIVE #\n");
#endif
   abort();
   return( 0);
}


#define n_cpp_directives    17

// in expected order of frequency
// egrep -h '^#' dependency/include/**/*.h /usr/include/**/*.h | \
//   sed 's/#[ ]*\([a-z]*\).*/\1/' | sort | uniq -c  | sort -r -n
//   90773 define       // 118794 total == 76%
//   10129 endif        // 8.5 %
//    6058 ifndef       // 5.1 %
//    4488 include      // 3.8 %
//    2130 ifdef        // 1.8 %
//    1942 if           // 1.6 % in sum 96.8%
//     946 else
//     590 import
//     514 pragma
//     464 elif
//     463 undef
//     185 error
//     101
//      11 warning

// missing or ignored:
//         include_next (gcc extension, probably wont support)
//         ident        (support but ignore (obsolete and dumb))
//         assert       (gcc extension)
//         unassert     (gcc extension)
//
struct mulle_cpp_directive   _mulle_cpp_directives[ n_cpp_directives] =
{
   { NULL,      0, handle_unknown   },

   { "define",  6, MulleCppDirectiveDefine  },
   { "endif",   5, MulleCppDirectiveEndif   },
   { "ifndef",  6, MulleCppDirectiveIfndef  },
   { "include", 7, MulleCppDirectiveInclude }, // include_next ?
   { "include_next", 12, MulleCppDirectiveIncludeNext },
   { "ifdef",   5, MulleCppDirectiveIfdef   },
   { "if",      2, MulleCppDirectiveIf      },

   { "import",  6, MulleCppDirectiveImport  }, // ObjC bias :)
   { "else",    4, MulleCppDirectiveElse    },
   { "pragma",  6, MulleCppDirectivePragma  },
   { "elif",    4, MulleCppDirectiveElif    },
   { "undef",   5, MulleCppDirectiveUndef   },
   { "error",   5, MulleCppDirectiveError   },
   { "warning", 7, MulleCppDirectiveWarning },
   { "line",    4, MulleCppDirectiveLine    },
   { "ident",   5, ignore_directive }
};

static NSUInteger   cpp_directives_hashes[ n_cpp_directives];


// return 0 for not found
int   _mulle_cpp_directive_index( struct lexer *l)
{
   unsigned int   i;
   size_t         length;

   // We know the collisions for the fnv1a hash (32 bit) for
   // various identifiers/keywords. anything <=5 has none.
   // check if the preprocessor needs to deal with it
   for( i = 1; i < n_cpp_directives; i++)
   {
      if( cpp_directives_hashes[ i] != _lexer_get_hash( l))
        continue;

      length = _lexer_get_token_bytelength( l);
      if( length != _mulle_cpp_directives[ i].length)
        continue;

      if( sizeof( NSInteger) == sizeof( uint32_t))
         switch( _mulle_cpp_directives[ i].length)
         {
         case 12 :
            if( ! _lexer_rangearray_memeq( _lexer_get_ranges( l),
                                           _mulle_cpp_directives[ i].string,
                                           _mulle_cpp_directives[ i].length))
            {
               return( 0);
            }
            break;
         case 7 :
            if( _lexer_get_token_byte( l, 1) != _mulle_cpp_directives[ i].string[ 1])
               return( 0);
            // fall thru
         case 6 :
            if( _lexer_get_token_byte( l, 0) != _mulle_cpp_directives[ i].string[ 0])
               return( 0);
         }
      return( i);
   }
   return( 0);
}


+ (void)  initializeDirectives
{
   NSUInteger   i;

   if( cpp_directives_hashes[ 1])
      return;

   for( i = 1; i < n_cpp_directives; i++)
   {
      cpp_directives_hashes[ i] = _mulle_fnv1a( _mulle_cpp_directives[ i].string,
                                                strlen( _mulle_cpp_directives[ i].string));
   }
}

@end
