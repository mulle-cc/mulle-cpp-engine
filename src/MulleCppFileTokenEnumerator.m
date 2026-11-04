//
//  MulleCppFile.m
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
#import "MulleCppFile.h"

#import "import-private.h"

#import "MulleCppFileTokenEnumerator+Directive.h"
#import "MulleCppFileTokenEnumerator+Pragma.h"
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
#endif



static char   *MulleCppIfStateCStringDescription( enum MulleCppIfState state)
{
   switch( state)
   {
   case MulleCppIfSleeping : return( "MulleCppIfSleeping");
   case MulleCppIfNoticing : return( "MulleCppIfNoticing");
   case MulleCppIfIgnoring : return( "MulleCppIfIgnoring");
   }
}


@implementation MulleCppFileTokenEnumerator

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


+ (void) initialize
{
   [self initializeDirectives];
   [self initializePragmas];
}


+ (instancetype) newWithFile:(MulleCppFile *) file
{
   NSData                        *data;
   MulleCppFileTokenEnumerator   *rover;

   rover = [self newWithCpp:[file cpp]];
   data  = [file data];
   lexer_init( &rover->_lexer, [data bytes], [data length]);
   rover->_file = [file retain];
   return( rover);
}


- (void) dealloc
{
   [_ifStack release];

   // the lexer data can only be thrown away here, as we
   // share it possibly using "-data"
   lexer_done( &_lexer);
   [_file release];

   [super dealloc];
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
         switch( [token tokenCode])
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


- (enum mulle_cpp_directive_rval) handleCppToken
{
   lexer_code_t                  code;
   MulleCppToken                   *token;
   enum mulle_cpp_directive_rval   rval;

   // at this point we know we have a '#' at the begining of a line

   // We could be in the ignored path of an #ifdef but we need tokens now
   // so unignore for now

   _lexer_unset_ignore_until_cpp( &self->_lexer);
   {
      // skip whitespace
      lexer_skip_space_or_comment_on_same_line( &self->_lexer);

      code = _lexer_get_code( &self->_lexer);
      switch( code)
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

   // tell the lexer to "bulk" scan lines
   if( _ignoring)
      _lexer_set_ignore_until_cpp( &self->_lexer);

   // as we are passed the directive, continue lexing like normal and get the
   // next token read

   if( rval == cpp_directive_continue)
   {
      // could be old state or just recently set state
      // this token read path knows about "ignored" (the only one)
      // lexer_ignored is never passed back
      do
         _lexer_next_token( &self->_lexer);
      while( _lexer_get_code( &self->_lexer) == lexer_ignored);
   }

   return( rval);
}


- (id) nextObject
{
   id                              value;
   int                             i;
   lexer_code_t                    code;
   MulleCppMacro                   *macro;
   MulleCppToken                   *token;
   MulleCppFile                    *file;
   NSString                        *key;
   NSString                        *s;
   struct lexer_token              *t;
   uintptr_t                       line;
   enum mulle_cpp_directive_rval   rval;

next_token:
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
   // leading whitespace in front of a cpp directive is not a token
   while( _lexer_get_code( &self->_lexer) == lexer_ignored)
      _lexer_next_token( &self->_lexer);
   if( _handlesDirectives)
   {
      code = _lexer_get_code( &self->_lexer);
      assert( code != lexer_ignored);
      while( code == lexer_cpp)
      {
         self->_directiveLine = _lexer_get_current_line( &self->_lexer);
         {
            rval = [self handleCppToken];
            [self->_cpp fileDidHandleDirective:[self file]];
         }
         self->_directiveLine = 0;

         switch( rval)
         {
         case cpp_directive_continue :
            code = _lexer_get_code( &self->_lexer);
            continue;

            // we could have an include here, so
            // we need to pull the token from the top rover of the stack
         case cpp_directive_next_rover    :
            return( [[self rootEnumerator] nextToken]);

         case cpp_directive_next_token    :
            goto next_token;

         case cpp_directive_current_token :
            break; // break to return_current_token
         }
         break;
      }
   }

   // Check if the token we got is outside the inclusion guard.
   // That's the custumara #ifndef ... endif header wrapper.
   // If yes, then consider the wrapper poisoned by it (directives need to
   // and do this as well)
   if( ! _lexer_is_eof( &self->_lexer))
      poisonWrapperInclusionIfOutsideIfndef( self);

   token = [MulleCppToken reusableTokenWithLexer:&self->_lexer
                                     reuseTokens:[self reuseTokens]
                                 allowLexerToken:YES];

   return( token);
}


- (void) checkIfStack
{
   if( [_ifStack count])
      [NSException raise:MulleCppSyntaxException
                  format:@"missing #endif"];
}


// rover did push, means self is now active for the first time
- (void) tokenEnumeratorDidPush:(MulleCppTokenEnumerator *) enumerator
{
   [super tokenEnumeratorDidPush:enumerator];

   self->_handlesDirectives = [enumerator isHandlingDirectives];

   [_cpp setCurrentFileTokenEnumerator:self];
}


// rover did pop, means self is now active again
- (void) tokenEnumeratorDidPop:(MulleCppTokenEnumerator *) enumerator
{
   [super tokenEnumeratorDidPop:enumerator];

   [_cpp setCurrentFileTokenEnumerator:self];

   self->_includeLine   = 0;
   self->_directiveLine = 0;
}


// rover will pop, means self is end of life
- (void) tokenEnumeratorWillPop:(MulleCppTokenEnumerator *) enumerator
{
   Class                         cls;
   NSEnumerator                  *rover;
   MulleCppFileTokenEnumerator   *parent;

   [super tokenEnumeratorWillPop:enumerator];

   [self checkIfStack];

   [_cpp setCurrentFileTokenEnumerator:nil];

   cls = [MulleCppFileTokenEnumerator class];
   rover = [[enumerator roverStack] reverseObjectEnumerator];
   while( parent = [rover nextObject])
      if( [parent isKindOfClass:cls])
         break;

   // nil out, so we don't stale away in cpp
   [_cpp file:[parent file] didIncludeFile:[self file]];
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


- (void) invalidate
{
   [_ifStack autorelease];
   _ifStack = nil;
}


# pragma mark - lexerInfo stacktrace

- (NSDictionary *) lexerInfo
{
   NSMutableDictionary       *info;
   NSString                  *s;
   NSNumber                  *nr;
   NSUInteger                line;

   info = [NSMutableDictionary dictionaryWithCapacity:4];
   s    = [self->_file filename];
   if( ! s)
      s = @"<unknown>";  // or what ?
   [info setObject:s
            forKey:MulleCppFilenameKey];
   s    = [self->_file directory];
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

@end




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

