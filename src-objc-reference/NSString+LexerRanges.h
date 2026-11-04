//
//  NSString+LexerRanges.m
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
// prefer a local NSString over one in import.h
#ifdef __has_include
# if __has_include( "NSString.h")
#  import "NSString.h"
# endif
#endif

// we wan't "import.h" always anyway
#import "import.h"


@interface NSString( LexerRanges)

//
// The character data is contained in one or more character ranges
// called lexer_range:
//
// lexer -> lexer_token -> lexer_rangearray -> lexer_range -> char *
//
// allocator should be NULL, if the character backing storage is "static".
// Then nothing will be freed on destruction.
// If it's not, then the character backing storage must have been copied to
// freeable storage using the given allocator.
// If the currently lexed token is a string, the surrounding " "  are removed
//
+ (instancetype) newWithLexer:(struct lexer *) l;

// use for strings enclosed in <> or "" (removes those)
+ (instancetype) newWithQuotedLexerRangeArray:(struct lexer_rangearray *) array
                                    allocator:(struct mulle_allocator *) allocator;

// use for strings with "" or <> already removed (usually tests)
+ (instancetype) newWithLexerRangeArray:(struct lexer_rangearray *) array
                                   hash:(NSUInteger) hash
                              allocator:(struct mulle_allocator *) allocator;
+ (instancetype) newWithLexerRangeArray:(struct lexer_rangearray *) array
                              allocator:(struct mulle_allocator *) allocator;


@end
