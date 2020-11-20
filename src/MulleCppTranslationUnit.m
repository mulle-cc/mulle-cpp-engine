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

#import "MulleCppTranslationUnit+Directive.h"
#import "MulleCppTranslationUnit+Pragma.h"
#import "MulleCpp.h"
#import "MulleCppFile.h"
#import "MulleCppToken.h"
#import "MulleCppTokenEnumerator.h"
#import "MulleCppMacro.h"
#import "NSString+LexerRanges.h"
#import "NSException+MulleCpp.h"

#import "cpp-lexer.h"


#if defined( DEBUG) || defined( MULLE_TEST)
# define TRACE_IF
# define TRACE_STATE
# define TRACE_TOKEN( token)  fprintf( stderr, "ENUMERATOR: %s\n", \
                                       token ? [[token debugDescription] UTF8String] : "nil")
#else
# define TRACE_TOKEN( token)
#endif


// keys of lexerInfo
NSString  *MulleCppLineKey      = @"line";
NSString  *MulleCppFilenameKey  = @"filename";
NSString  *MulleCppDirectoryKey = @"directory";
NSString  *MulleCppSourceKey    = @"source";
NSString  *MulleCppColumnKey    = @"column";


@implementation MulleCppIf

+ (instancetype) newWithLine:(NSUInteger) line
{
   MulleCppIf   *ifMemo;

   assert( line);

   ifMemo = NSAllocateObject( self, 0, NULL);
   ifMemo->_line = line;
   return( ifMemo);
}


- (NSUInteger) line
{
   return( _line);
}



static char   *MulleCppIfStateCStringDescription( enum MulleCppIfState state)
{
   switch( state)
   {
   case MulleCppIfSleeping : return( "MulleCppIfSleeping");
   case MulleCppIfNoticing : return( "MulleCppIfNoticing");
   case MulleCppIfIgnoring : return( "MulleCppIfIgnoring");
   }
}


#ifdef TRACE_IF
- (void) setState:(enum MulleCppIfState) state
{
   fprintf( stderr, "IF %ld STATE %s -> %s\n",
                    _line,
                    MulleCppIfStateCStringDescription( _state),
                    MulleCppIfStateCStringDescription( state));
   _state = state;
}
#endif


@end


@implementation MulleCppTranslationUnit


static inline void   setWrapperInclusionState( MulleCppTranslationUnit *self,
                                               enum MulleCppWrapperInclusionState state)
{
#ifdef TRACE_STATE
   fprintf( stderr, "WRAPPER %d -> %d\n", self->_wrapperInclusionState, state);
#endif
   self->_wrapperInclusionState = state;
}


static inline void   poisonWrapperInclusionIfOutsideIfndef( MulleCppTranslationUnit *self)
{
   // matches: MulleCppWrapperInclusionIfndefSeen
   //          MulleCppWrapperInclusionDefineSeen
   //          MulleCppWrapperInclusionPoisoned
   if( ! (self->_wrapperInclusionState & 0x1))
      setWrapperInclusionState( self, MulleCppWrapperInclusionPoisoned);
}


+ (void) initialize
{
   [self initializeDirectives];
   [self initializePragmas];
}


- (instancetype) initWithData:(NSData *) data
{
   if( ! data)
      return( nil);

   lexer_init( &_lexer, [data bytes], [data length]);
   _MulleCppReuseTokensInit( &_reuseTokens);

   _handlesDirectives              = YES;
   // _tokenizesWhitespaceAndComments = YES;

   return( self);
}


- (instancetype) initWithUTF8Data:(struct mulle_utf8data) data
{
   lexer_init( &_lexer, data.characters, data.length);
   _MulleCppReuseTokensInit( &_reuseTokens);

   _handlesDirectives              = YES;
   // _tokenizesWhitespaceAndComments = YES;

   return( self);
}


- (instancetype) initWithCString:(char *) s
{
   if( ! s)
      return( nil);
   return( [self initWithUTF8Data:mulle_utf8data_make( (mulle_utf8_t *) s, strlen( s))]);
}


- (instancetype) initWithString:(NSString *) s;
{
   NSData   *data;

   data = [s dataUsingEncoding:NSUTF8StringEncoding];
   return( [self initWithData:data]);
}


- (void) dealloc
{
   MulleCppReuseTokensDone( &_reuseTokens);

   [_ifStack release];
   [_tokenRover release];
   [_wrapperInclusionKey release];

   // the lexer data can only be thrown away here, as we
   // share it possibly using "-data"
   lexer_done( &_lexer);

   [super dealloc];
}


//
// only valid after file inclusion is done
//
- (NSString *) wrapperInclusionKey
{
   return( _wrapperInclusionState == MulleCppWrapperInclusionEndifSeen ?
            _wrapperInclusionKey : nil);
}


- (NSUInteger) line
{
   NSUInteger   line;

   if( _includeLine)
      return( _includeLine);
   if( _directiveLine)
      return( _directiveLine);
   line  = _lexer_get_current_line( &self->_lexer);
   return( line);
}


- (NSUInteger) lastDirectiveLine
{
   return( _directiveLine);
}



- (NSData *) data
{
   return( [[[NSData alloc] mulleInitWithBytesNoCopy:self->_lexer.file_start
                                              length:self->_lexer.file_end - self->_lexer.file_start
                                       sharingObject:self] autorelease]);
}

- (void) setCpp:(MulleCpp *) cpp
{
   _cpp = cpp;
}


/*
 *
 */
- (void) expandTokens:(NSMutableArray *) tokens
           parameters:(NSArray *) parameters
            arguments:(NSArray *) arguments
{
   MulleCppMacro  *macro;
   MulleCppToken  *token;
   NSUInteger     i, n;
   NSUInteger     j;
   NSUInteger     depth;
   NSArray        *other;
   NSString       *key;

   depth = 0;
   n     = [tokens count];

   for( i = 0; i < n; i++)
   {
      token = [tokens objectAtIndex:i];
      switch( [token tokenType])
      {
      default :
         depth = 0;
         continue;

      case MulleCppIdentifierTokenType :
         key = [token object];
         if( parameters)
         {
            j = [parameters indexOfObject:key];
            if( j != NSNotFound)
            {
               other = [arguments objectAtIndex:j];
               [tokens replaceObjectsInRange:NSMakeRange( i, 1)
                        withObjectsFromArray:other];
               --i;  // continue expansion in same place
               continue;
            }
         }

         assert( self->_cpp);
         macro = [self->_cpp macroForKey:key];
         if( ! macro)
         {
            depth = 0;
            continue;
         }

         other = [macro tokens];
         if( [macro isObjectMacro])
         {
            [tokens replaceObjectsInRange:NSMakeRange( i, 1)
                     withObjectsFromArray:other];
            --i;  // continue expansion in same place
            continue;
         }
         // expand function macro
         // TODO
         abort();

      case MulleCppSimpleTokenType :
         switch( [token opcode])
         {
         default              :
            depth = 0;
            continue;
         case lexer_hash      :  // stringize
         case lexer_hash_hash :  // concat
            ;
         }

      }
      if( [token isIdentifier])
         return;
   }
}


- (void) lexerLoop
{
   IMP             tokenIMP;
   MulleCppToken   *token;

   tokenIMP = [self methodForSelector:@selector( nextObject)];
   while( token = (void *) MulleObjCIMPCall0( tokenIMP, self, @selector( nextObject)))
   {
   }
}


- (void) removeTrailingSpaceTokensFromArray:(NSMutableArray *) array
{
   MulleCppToken   *token;

   for(;;)
   {
      token = [array lastObject];
      if( ! [token isSpace])
         return;
      [array removeLastObject];
   }
}


- (NSEnumerator *) enumerateTokensInArray:(NSArray *) tokens
{
   return( [tokens tokenEnumeratorWithCpp:_cpp]);
}


//
// expandMacro will produce an enumerator for _tokenRover
//
- (NSEnumerator *) enumerateTokensOfMacro:(MulleCppMacro *) macro
{
   id               tokens;
   MulleCppMacro    *subMacro;
   MulleCppToken    *token;
   NSEnumerator     *rover;
   NSMutableArray   *arguments;
   NSString         *key;

   if( [macro isObjectMacro])
      return( [macro tokenEnumeratorWithCpp:_cpp
                                  arguments:nil]);
   // parse '(' <token>+, ... ') and then use this to invoke
   //
   // parse  #define X(a,b) as '(' <identifier> ',' ...) <identifier>
   // or  #define X
   //
   lexer_skip_space_or_comment( &self->_lexer);
   if( _lexer_get_opcode( &self->_lexer) != lexer_parenthesis_l)
      [NSException raise:MulleCppSyntaxException
                  format:@"'(' expected"];

   arguments = [NSMutableArray array];
   tokens    = [NSMutableArray array];
   for(;;)
   {
      lexer_skip_space_or_comment( &self->_lexer);
      switch( _lexer_get_opcode( &self->_lexer))
      {
      case lexer_comma         :
      case lexer_parenthesis_r :
         [self removeTrailingSpaceTokensFromArray:tokens];
         [arguments addObject:tokens];
         // exit
         if( _lexer_get_opcode( &self->_lexer) == lexer_parenthesis_r)
            return( [macro tokenEnumeratorWithCpp:_cpp
                                        arguments:arguments]);
         tokens = [NSMutableArray array];
         continue;
      }

      token = [MulleCppToken newWithLexer:&self->_lexer];
      if( [token isIdentifier])
      {
         key      = [token object];
         subMacro = [_cpp macroForKey:key];
         if( subMacro)
         {
            [token release];

            rover = [self enumerateTokensOfMacro:subMacro];
            [tokens addObjectsFromArray:[rover allObjects]];
            continue;
         }
      }
      [tokens mulleAddRetainedObject:token];
   }
}


- (enum mulle_cpp_directive_rval) handleCppToken
{
   lexer_opcode_t                  opcode;
   MulleCppToken                   *token;
   enum mulle_cpp_directive_rval   rval;

   // at this point we know we have a '#' at the begining of a line

   // We could be in the ignored path of an #ifdef but we need tokens now
   // so unignore for now

   _lexer_unignore_until_cpp( &self->_lexer);
   {
      // skip whitespace
      lexer_skip_space_or_comment_on_same_line( &self->_lexer);

      opcode = _lexer_get_opcode( &self->_lexer);
      switch( opcode)
      {
      case lexer_newline :
      case lexer_eof :
         rval = cpp_directive_continue;
         break;

      // extra flag
      case lexer_integer : // need a positive integer
         _mulle_cpp_handle_implicit_line( self);
         rval = cpp_directive_current_token;
         break;

      case lexer_identifier :
         // each directive has to handle the #ifdef/#define detection
         // poisoning...
         rval = _mulle_cpp_call_directive( &self->_lexer, self);
         break;

      default :
         [NSException raise:MulleCppSyntaxException
                     format:@"invalid preprocessing directive after '#'"];
      }
   }
   if( _ignoring)
      _lexer_ignore_until_cpp( &self->_lexer);

   if( rval == cpp_directive_continue)
   {
      // could be old state or just recently set state
      // this token read path knows about "ignored" (the only one)
      // lexer_ignored is never passed back
      do
         _lexer_next_token( &self->_lexer);
      while( _lexer_get_opcode( &self->_lexer) == lexer_ignored);
   }

   return( rval);
}



- (MulleCppToken *) nextObject
{
   id                              value;
   int                             i;
   lexer_opcode_t                  opcode;
   MulleCppMacro                   *macro;
   MulleCppToken                   *token;
   MulleCppFile                    *file;
   NSString                        *key;
   NSString                        *s;
   struct lexer_token              *t;
   uintptr_t                       line;
   enum mulle_cpp_directive_rval   rval;

   // the identifiers in the _tokenRover are already fully expanded
   // so don't recheck
next_token:
   if( _tokenRover)
   {
      while( token = [_tokenRover nextObject])
      {
         if( _tokenizesWhitespaceAndComments || ! [token isSpace])
         {
            TRACE_TOKEN( token);
            return( token);
         }
      }

      file = (MulleCppFile *) _tokenRover;
      [_tokenRover autorelease];
      _tokenRover = nil;

      // as
      if( [file isKindOfClass:[MulleCppFile class]])
      {
         [_cpp translationUnit:self
                didIncludeFile:file];
      }
   }

   // gcc does this stupid thing, where the included file is actually
   // analyzed for the form:
   //
   // #ifdef _whatevs
   // #define _whatevs
   // ... all other statements
   // #endif
   //
   // to detect include wrappers instead of using #pragma once or #import...
   // So we need to do this too :(
   //
   // lex an actual token
   _lexer_next_token( &self->_lexer);
   opcode = _lexer_get_opcode( &self->_lexer);
   assert( opcode != lexer_ignored);
   if( _handlesDirectives)
      while( opcode == lexer_cpp)
      {
         self->_directiveLine = _lexer_get_current_line( &self->_lexer);
         {
            rval = [self handleCppToken];
            [self->_cpp translationUnitDidHandleDirective:self];
         }
         self->_directiveLine = 0;
         switch( rval)
         {
         case cpp_directive_continue :
            opcode = _lexer_get_opcode( &self->_lexer);
            continue;

         case cpp_directive_next_token    :
            goto next_token;

         case cpp_directive_current_token :
            break; // break to return_current_token
         }
         break;
      }

return_current_token:
   if( _lexer_is_space( &self->_lexer))
   {
      if( ! _tokenizesWhitespaceAndComments)
         goto next_token;
   }
   else
   {
      // so check if the token we got is outside the inclusion guard, if
      // yes, then consider the wrapper poisoned by it (directives need to
      // and do this as well)
      if( ! _lexer_is_eof( &self->_lexer))
         poisonWrapperInclusionIfOutsideIfndef( self);
   }

   token = [MulleCppToken reusableTokenWithLexer:&self->_lexer
                                     reuseTokens:&self->_reuseTokens
                                 allowLexerToken:YES];
   //
   // if it is a pure lexer identifier, we still need to check for macros
   // unless we are in "pass-through" moder
   if( _handlesDirectives && [token isIdentifier])
   {
      key   = [token object];
      NSParameterAssert( [key isKindOfClass:[NSString class]]);
      macro = [_cpp macroForKey:key];
      if( macro)
      {
         // this can generate quite a few autoreleases, which we can tidy up
         @autoreleasepool
         {
            assert( ! _tokenRover);  // can't be otherwise but ... paranoia
            _tokenRover = [[self enumerateTokensOfMacro:macro] retain];
         }
         goto next_token;
      }
   }

   TRACE_TOKEN( token);
   return( token);
}


// the returned token from "nextObject" can be a reuse token, which we
// can't retain, so we copy all tokens instead
- (NSArray *) allObjects
{
   NSMutableArray  *array;
   IMP             impNext;
   SEL             selNext;
   IMP             impAdd;
   SEL             selAdd;
   MulleCppToken   *token;

   array   = [NSMutableArray array];
   selAdd  = @selector( mulleAddRetainedObject:);
   impAdd  = [array methodForSelector:selAdd];
   selNext = @selector( nextObject);
   impNext = [self methodForSelector:selNext];

   while( token = MulleObjCIMPCall0( impNext, self, selNext))
   {
      token = [token copy];
      MulleObjCIMPCall( impAdd, array, selAdd, token);
   }
   return( array);
}


- (void) checkIfStack
{
   if( ! [_ifStack count])
      return;

   [NSException raise:MulleCppSyntaxException
               format:@"missing #endif"];
}



- (void) pushRetainedIf:(MulleCppIf *) marker
{
   if( ! _ifStack)
      _ifStack = [NSMutableArray new];
#ifdef TRACE_IF
   fprintf( stderr, "IF %lu STATE %s PUSH\n",
               (unsigned long) [marker line],
               MulleCppIfStateCStringDescription( [marker state]));
#endif
   [_ifStack mulleAddRetainedObject:marker];
}


- (void) pushIf:(MulleCppIf *) marker
{
   if( ! _ifStack)
      _ifStack = [NSMutableArray new];
#ifdef TRACE_IF
   fprintf( stderr, "IF %lu STATE %s PUSH\n",
               (unsigned long) [marker line],
               MulleCppIfStateCStringDescription( [marker state]));
#endif
   [_ifStack addObject:marker];
}


- (MulleCppIf *) peekIf
{
   return( [_ifStack lastObject]);
}


- (MulleCppIf *) popIf
{
   MulleCppIf   *marker;

   marker = [_ifStack mulleRemoveLastObject];
#ifdef TRACE_IF
   fprintf( stderr, "IF %lu STATE %s POP\n",
               (unsigned long) [marker line],
               MulleCppIfStateCStringDescription( [marker state]));
#endif
   return( marker);
}


- (BOOL) debugLexer
{
   return( _lexer_is_debug( &_lexer) ?  YES : NO);
}


- (void) setDebugLexer:(BOOL) flag
{
#ifdef DEBUG
   _lexer_set_debug( &_lexer, flag);
#endif
}


# pragma mark - lexerInfo stacktrace

- (NSDictionary *) lexerInfo
{
   NSMutableDictionary   *info;
   NSString              *s;
   NSNumber              *nr;
   NSUInteger            line;

   info = [NSMutableDictionary dictionaryWithCapacity:4];
   s    = [self filename];
   if( ! s)
      s = @"<unknown>";  // or what ?
   [info setObject:s
            forKey:MulleCppFilenameKey];
   s    = [self directory];
   if( s)
      [info setObject:s
               forKey:MulleCppDirectoryKey];
   line  = [self line];
   nr    = [NSNumber numberWithUnsignedInteger:line];
   [info setObject:nr
            forKey:MulleCppLineKey];
   //
   // TODO: pick current token, retrieve source and column from lexer
   //
   return( info);
}


- (void) appendLexerInfosToArray:(NSMutableArray *) array
{
   NSDictionary     *info;

   info  = [self lexerInfo];
   [array addObject:info];

   if( [_tokenRover respondsToSelector:@selector( appendLexerInfosToArray:)])
      [(id) _tokenRover appendLexerInfosToArray:array];
}


- (NSArray *) stacktraceInfos
{
   NSMutableArray   *array;

   array = [NSMutableArray array];
   [self appendLexerInfosToArray:array];
   return( array);
}

@end
