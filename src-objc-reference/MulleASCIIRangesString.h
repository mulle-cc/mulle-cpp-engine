//
//  MulleASCIIRangesString.m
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
#ifdef __has_include
# if __has_include( "NSString.h")
#  import "NSString.h"
# endif
#endif

#import "import.h"

// YOU CANT'T SUBCLASS THIS EASILY, ITS VARIABLY SIZED
@interface MulleASCIIRangesString : NSString
{
   NSUInteger                _hash;
   NSUInteger                _length;
   NSUInteger                _count;

   // because we create MulleASCIIRangesString of varying sizes
   // its even more tricky to store extra ivars in the object
   // for now we place them here, though it wastes space for
   // pure MulleASCIIRangesString
   union
   {
      struct mulle_allocator   *allocator;
      id                       sharingObject;
   } _subclassStorage;
   struct mulle_asciidata      _datas[ 1];
}

// need lexer for precomputed hash, use this
+ (instancetype) newWithLexerRangeArray:(struct lexer_rangearray *) array
                                   hash:(NSUInteger) hash
                              allocator:(struct mulle_allocator *) allocator;

+ (instancetype) newWithQuotedLexerRangeArray:(struct lexer_rangearray *) array
                                    allocator:(struct mulle_allocator *) allocator;

@end


