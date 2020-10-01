//
//  MulleCppTranslationUnit.m
//  MulleCPreprocessor
//
//  Copyright (c) 2020 Nat! - Mulle kybernetiK.
//  Copyright (c) 2020 Codeon GmbH.
//  All rights reserved.
//
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  Redistributions of source code must retain the above copyright notice, this
//  list of conditions and the following disclaimer.
//
//  Redistributions in binary form must reproduce the above copyright notice,
//  this list of conditions and the following disclaimer in the documentation
//  and/or other materials provided with the distribution.
//
//  Neither the name of Mulle kybernetiK nor the names of its contributors
//  may be used to endorse or promote products derived from this software
//  without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
//
#import "MulleCppTranslationUnit.h"

#import "import-private.h"

#import "NSString+LexerRanges.h"
#import "MulleCpp.h"
#import "MulleCppToken.h"
#import "MulleCppMacro.h"


@implementation MulleCppIf

+ (instancetype) newWithLine:(uintptr_t) line
{
   MulleCppIf   *ifMemo;

   ifMemo = NSAllocateObject( self, 0, NULL);
   ifMemo->_line = line;
   return( ifMemo);
}

@end


@implementation MulleCppTranslationUnit

- (instancetype) initWithData:(NSData *) data
{
   if( ! data)
      return( nil);

   // allow reuse of instance
   lexer_done( &_lexer);
   lexer_init( &_lexer, [data bytes], [data length]);

   return( self);
}


- (instancetype) initWithUTF8Data:(struct mulle_utf8_data) data
{
   // allow reuse of instance
   lexer_done( &_lexer);
   lexer_init( &_lexer, data.characters, data.length);

   return( self);
}


- (instancetype) initWithCString:(char *) s
{
   if( ! s)
      return( nil);
   return( [self initWithUTF8Data:mulle_utf8_data_make( (mulle_utf8_t *) s, strlen( s))]);
}


- (instancetype) initWithString:(NSString *) s;
{
   NSData   *data;

   data = [s dataUsingEncoding:NSUTF8StringEncoding];
   return( [self initWithData:data]);
}


static void   handle_implicit_line( MulleCppTranslationUnit *self)
{
}

//
// The current token is ignored, except for the linenumber.
// The next tokens are skipped until "not space" or a new line
//
// return 0: whitespace and comments skipped (or none present),
//           current token is on same logical line  after space
//        1: new line or eof encountered, current token is on new line
//           can also be space
//
static int   lexer_skip_space_on_same_line( struct lexer *l)
{
   for(;;)
   {
      _lexer_next_token( l);
      if( _lexer_is_logical_line_end( l))
         return( 1);
      if( ! _lexer_is_space( l))
         return( 0);
   }
}

static void   lexer_skip_all_on_same_line( struct lexer *l)
{
   do
      _lexer_next_token( l);
   while( _lexer_is_logical_line_end( l));
}


// current token is ignored!
static NSString   *lexer_identifier_as_string_on_same_line( struct lexer *l)
{
   NSString   *key;

   if( lexer_skip_space_on_same_line( l) == 0)
   {
      if( _lexer_is_identifier( l))
      {
         key = [[NSString newWithLexer:l
                             allocator:NULL] autorelease];
         return( key);
      }
   }
   return( nil);
}


static void   handle_define( MulleCppTranslationUnit *self)
{
   BOOL                 commaOK;
   MulleCppMacro        *macro;
   MulleCppToken        *token;
   NSMutableArray       *tokens;
   NSString             *key;
   NSString             *parameterName;

   // we are past ^ '#' "define"
   // parse <whitespace|multiline_comment><identifier>
   key = lexer_identifier_as_string_on_same_line( &self->_lexer);
   if( ! key)
      [NSException raise:NSGenericException
                  format:@"missing identifier for #define"];

   if( [self->_cpp macroForKey:key])
      [NSException raise:NSGenericException
                  format:@"key %@ already defined", key];

   macro = [MulleCppMacro new];
   [macro setName:key];

   //
   // parse  #define X(a,b) as '(' <identifier> ',' ...) <identifier>
   // or  #define X
   //
   _lexer_next_token( &self->_lexer);
   if( _lexer_get_opcode( &self->_lexer) == lexer_parenthesis_l)
   {
      [macro setFunctionMacro:YES];
      for(;;)
      {
         parameterName = lexer_identifier_as_string_on_same_line( &self->_lexer);
         if( ! parameterName)
         {
            if( _lexer_get_opcode( &self->_lexer) == lexer_parenthesis_r)
               break;
            [NSException raise:NSGenericException
                        format:@"')' or identifier expected"];
         }
         [macro addToParameters:parameterName];

         // skip parameter token, if next token is a ',' redo the loop
         if( lexer_skip_space_on_same_line( &self->_lexer))
            [NSException raise:NSGenericException
                        format:@"')' or identifier expected"];
         if( _lexer_get_opcode( &self->_lexer) != lexer_comma)
            break;
      }
      if( _lexer_get_opcode( &self->_lexer) != lexer_parenthesis_r)
         [NSException raise:NSGenericException
                     format:@"')' or identifier expected"];
      _lexer_next_token( &self->_lexer);
   }

   // now grab all the remaining tokens and store them into tokens array
   tokens = [NSMutableArray array];
   for(;;)
   {
      // we store everything until we hit space that contains a newline
      // or eof
      if( _lexer_is_logical_line_end( &self->_lexer))  // newline or eof
      {
         [macro setTokens:tokens];
         [self->_cpp setRetainedMacro:macro
                               forKey:key];
         return;
      }
      token = [MulleCppToken newWithLexer:&self->_lexer];
      [tokens mulleAddRetainedObject:token];
      _lexer_next_token( &self->_lexer);
   }
}

static void   _handle_if_elif( MulleCppTranslationUnit *self, char *if_elif)
{
   // we are past ^ '#' "define"
   // parse <whitespace|multiline_comment><identifier>
   if( lexer_skip_space_on_same_line( &self->_lexer) == 1)
      [NSException raise:NSGenericException
                  format:@"missing expression after #%s", if_elif];
}


static void   handle_if( MulleCppTranslationUnit *self)
{
   _handle_if_elif( self, "if");
}


static void   _handle_ifdef( MulleCppTranslationUnit *self,
                             BOOL invert,
                             char *directive)
{
   NSString              *key;
   BOOL                  isDefined;
   MulleCppIf            *ifMemo;
   enum MulleCppIfState  state;

   // handle defined( x) and then move to handle_if_common
   // we are past ^ '#' "define"
   // parse <whitespace|multiline_comment><identifier>
   key = lexer_identifier_as_string_on_same_line( &self->_lexer);
   if( ! key)
      [NSException raise:NSGenericException
                  format:@"missing identifier for #%s", directive];

   ifMemo     = [MulleCppIf newWithLine:_lexer_get_start_line( &self->_lexer)];
   isDefined  = [self->_cpp macroForKey:key] ? ! invert : invert;
   state      = isDefined ? MulleCppIfYES : MulleCppIfNO;
   [ifMemo setState:state];
   [self pushRetainedIf:ifMemo];  // keep decoding

   if( state == MulleCppIfNO)
      ++self->_ignoring;

   // scoop up space until newline, complain if not newline
   if( lexer_skip_space_on_same_line( &self->_lexer) == 0)
   {
      [NSException raise:NSGenericException
                  format:@"unexpected input after #%s key", directive];
   }
}


static void   handle_ifdef( MulleCppTranslationUnit *self)
{
   _handle_ifdef( self, NO, "ifdef");
}


static void   handle_ifndef( MulleCppTranslationUnit *self)
{
   // handle ! defined( x) and then move to handle_if_common
   _handle_ifdef( self, YES, "ifndef");
}


static enum MulleCppIfState    _handle_else_elif( MulleCppTranslationUnit *self,
                                                  char *else_elif)
{
   MulleCppIf   *ifMemo;

   ifMemo = [self peekIf];
   switch( [ifMemo state])
   {
   default :
      [NSException raise:NSGenericException
                  format:@"#%s without matching #if", else_elif];

   case MulleCppIfYES :
      ++self->_ignoring;
      [ifMemo setState:MulleCppElseNO];
      return( MulleCppElseNO);

   case MulleCppIfNO :
      [ifMemo setState:MulleCppElseYES];
      assert( self->_ignoring);
      --self->_ignoring;
   }
   return( MulleCppElseYES);
}



static void   handle_else( MulleCppTranslationUnit *self)
{
   _handle_else_elif( self, "else");
   if( lexer_skip_space_on_same_line( &self->_lexer) == 0)
   {
      [NSException raise:NSGenericException
                  format:@"unexpected input after #else"];
   }
}


static void   handle_elif( MulleCppTranslationUnit *self)
{
   if( _handle_else_elif( self, "elif") == MulleCppElseYES)
   {
      _handle_if_elif( self, "elif");
      return;
   }

   lexer_skip_all_on_same_line( &self->_lexer);
}


static void   handle_endif( MulleCppTranslationUnit *self)
{
   MulleCppIf   *ifMemo;

   ifMemo = [self popIf];
   if( ! ifMemo)
      [NSException raise:NSGenericException
                  format:@"#endif without matching #if"];

   if( [ifMemo state] == MulleCppElseNO)
   {
      assert( self->_ignoring);
      --self->_ignoring;
   }

   // scoop up space until newline, complain if not newline
   if( lexer_skip_space_on_same_line( &self->_lexer) == 0)
   {
      [NSException raise:NSGenericException
                  format:@"unexpected input after #endif"];
   }
}


static void   handle_undef( MulleCppTranslationUnit *self)
{
   NSString     *key;
   BOOL         isDefined;
   MulleCppIf   *ifMemo;

   // parse <whitespace|multiline_comment><identifier>
   key = lexer_identifier_as_string_on_same_line( &self->_lexer);
   if( ! key)
      [NSException raise:NSGenericException
                  format:@"missing identifier for #undef"];

   [self->_cpp removeMacroForKey:key];

   // scoop up space until newline, complain if not newline
   if( lexer_skip_space_on_same_line( &self->_lexer) == 0)
   {
      [NSException raise:NSGenericException
                  format:@"unexpected input after #undef"];
   }
}


static void   handle_include( MulleCppTranslationUnit *self)
{
}


static void   handle_import( MulleCppTranslationUnit *self)
{
}


static void   handle_pragma( MulleCppTranslationUnit *self)
{
}


static void   handle_error( MulleCppTranslationUnit *self)
{
}


static void   handle_warning( MulleCppTranslationUnit *self )
{
}


static void   handle_line( MulleCppTranslationUnit *self)
{
}


static void   handle_unknown( MulleCppTranslationUnit *self)
{
   mulle_utf8_t         buf[ 64];
   size_t               length;
   struct lexer_token   *t;

   t      = _lexer_get_token( &self->_lexer);
   length = _lexer_token_get_bytes( t, buf, sizeof( buf));
   [NSException raise:NSGenericException
               format:@"unknown directive \"%.*s%s\"}",
                  (int) length, (char *) buf, length == sizeof(buf) ? "..." : ""];
}


#define n_cpp_directives      15
#define i_ccp_keyword_line    13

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

typedef void    cpp_directive_handler( MulleCppTranslationUnit *self);

static struct cpp_directive
{
   char                    *string;
   unsigned int            length;
   cpp_directive_handler   *handler;
} cpp_directives[ n_cpp_directives] =
{
   { NULL,      0, handle_unknown  },

   { "define",  6, handle_define  },
   { "endif",   5, handle_endif   },
   { "ifndef",  6, handle_ifndef  },
   { "include", 7, handle_include },
   { "ifdef",   5, handle_ifdef   },
   { "if",      2, handle_if      },

   { "import",  6, handle_import  },  // ObjC bias :)
   { "else",    4, handle_else    },
   { "pragma",  6, handle_pragma  },
   { "elif",    4, handle_elif    },
   { "undef",   5, handle_undef   },
   { "error",   5, handle_error   },
   { "warning", 7, handle_warning },
   { "line",    4, handle_line    }
};

static NSUInteger   cpp_directives_hashes[ n_cpp_directives];


// return 0 for not found
static int   _cpp_directive_index_for_lexer_token( struct lexer *l)
{
   unsigned int   i;
   size_t         length;

   // We know the collisions for the fnv1a hash (32 bit) for
   // various identifiers/keywords. anything <=5 has none.
   // check if the preprocessor needs to deal with it
   for( i = 1; i < n_cpp_directives; i++)
   {
      if( cpp_directives_hashes[ i] != l->hash)
        continue;

      length = _lexer_get_token_bytelength( l);
      if( length != cpp_directives[ i].length)
        continue;

      if( sizeof( NSInteger) == sizeof( uint32_t))
         switch( cpp_directives[ i].length)
         {
         case 7 :
            if( _lexer_get_token_byte( l, 1) != cpp_directives[ i].string[ 1])
               return( 0);
         case 6 :
            if( _lexer_get_token_byte( l, 0) != cpp_directives[ i].string[ 0])
               return( 0);
         }
      return( i);
   }
   return( 0);
}


+ (void) initialize
{
   NSUInteger   i;

   if( cpp_directives_hashes[ 1])
      return;

   for( i = 1; i < n_cpp_directives; i++)
   {
      cpp_directives_hashes[ i] = _mulle_fnv1a( cpp_directives[ i].string,
                                                strlen( cpp_directives[ i].string));
   }
}


- (void) dealloc
{
   [_ifStack release];
   lexer_done( &_lexer);

   [super dealloc];
}


- (void) lexerLoop
{
   IMP                  tokenIMP;
   struct lexer_token   *t;

   tokenIMP = [self methodForSelector:@selector( nextToken)];
   while( t = (void *) MulleObjCIMPCall0( tokenIMP, self, @selector( nextLexerToken)))
      if( _lexer_token_is_eof( t))
         break;
}

//
// here lexer tokens are read. we ignore comments, interpret '#' directives
// but don't perform conversions to MulleCppToken yet (except if running
// into a #define (probably)
//
- (struct lexer_token *) nextLexerToken
{
   id                  value;
   int                 i;
   lexer_opcode_t      opcode;
   NSString            *s;
   struct lexer_token  *t;
   uintptr_t           line;

   _lexer_next_token( &self->_lexer);
   assert( _lexer_get_opcode( &self->_lexer) != ignored);
   for(;;)
   {
      if( _lexer_get_opcode( &self->_lexer) != cpp)
         return( _lexer_get_token( &self->_lexer));

      // could be in the ignored path of an #ifdef but we need tokens now
      _lexer_unignore_until_cpp( &self->_lexer);
      if( lexer_skip_space_on_same_line( &self->_lexer) == 0)
      {
         opcode = _lexer_get_opcode( &self->_lexer);
         switch( opcode)
         {
         // extra flag
         case integer : // need a positive integer
            handle_implicit_line( self);
            break;

         case identifier :
            i = _cpp_directive_index_for_lexer_token( &self->_lexer);
            (cpp_directives[ i].handler)( self);
            break;

         default :
            [NSException raise:NSGenericException
                        format:@"unexpected input after '#'"];
         }
      }

      // could be old state or just recently set state
      if( _ignoring)
         _lexer_ignore_until_cpp( &self->_lexer);

      // this token read path knows about "ignored"
      do
         _lexer_next_token( &self->_lexer);
      while( _lexer_get_opcode( &self->_lexer) == ignored);
   }
}


static void   *nop( void *self, SEL sel, void *param)
{
   return( 0);
}


- (void) _syncActionIMP
{
   _actionIMP = (IMP) nop;
   if( _target && _action)
   {
      _actionIMP = [_target methodForSelector:_action];
      if( ! _actionIMP)
         [NSException raise:NSGenericException
                     format:@"target/action does not resolve to an actual implementation"];
   }
   _lexer_set_callback( &_lexer, (lexer_callback *) _actionIMP, self, 0);
}


- (void) setTarget:(id) target
{
   _target = target;
   [self _syncActionIMP];
}


- (void) setAction:(SEL) action
{
   _action = action;
   [self _syncActionIMP];
}

- (void) pushRetainedIf:(MulleCppIf *) token
{
   if( ! _ifStack)
      _ifStack = [NSMutableArray new];
   [_ifStack mulleAddRetainedObject:token];
}


- (void) pushIf:(MulleCppIf *) token
{
   if( ! _ifStack)
      _ifStack = [NSMutableArray new];
   [_ifStack addObject:token];
}


- (MulleCppIf *) peekIf
{
   return( [_ifStack lastObject]);
}


- (MulleCppIf *) popIf
{
   return( [_ifStack mulleRemoveLastObject]);
}


- (BOOL) debug
{
   return( _lexer_is_debug( &_lexer) ?  YES : NO);
}


- (void) setDebug:(BOOL) flag
{
#ifdef DEBUG
   _lexer_set_debug( &_lexer, flag);
#endif
}

@end


