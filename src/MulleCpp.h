#import "import.h"


enum
{
   MulleCppDebugTokens         = 0x1,
   MulleCppDebugTokenStream    = 0x2,
   MulleCppDebugTokenFile      = 0x4,
   MulleCppDebugLexer          = 0x8
};


enum
{
   MulleCppDumpTitled          = 0x001,

   MulleCppDumpDefinitions     = 0x002,
   MulleCppDumpBuiltinIncludes = 0x004,
   MulleCppDumpQuoteIncludes   = 0x008,
   MulleCppDumpSystemIncludes  = 0x010,
   MulleCppDumpIncludes        = 0x020,
   MulleCppDumpSysroot         = 0x040,
   MulleCppDumpFlags           = 0x080
};


enum
{
   MulleCppTraceSearch         = 0x1,
   MulleCppTraceInclude        = 0x2,
   MulleCppTraceDeduplication  = 0x4
};


enum MulleCppInputType
{
   MulleCppInputIsData,
   MulleCppInputIsFileHandle
};


@class MulleCpp;
@class MulleCppMacro;


struct MulleCppToken
{
   unsigned int              opcode;
   uintptr_t                 line;
   struct lexer_rangearray   ranges;
   MulleCpp                  *owner; // most often a MulleCppSourceFile
};


struct MulleCppIdentifierToken
{
   struct MulleCppToken   base;
   uintptr_t              hash;
   NSString               *identifier;
};


struct MulleCppStringToken
{
   struct MulleCppToken   base;
   NSString               *string;
};


struct MulleCppNumberToken
{
   struct MulleCppToken   base;
   NSNumber               *number;
};


struct MulleCppConstantToken
{
   struct MulleCppToken   base;
   NSNumber               *constant;
};

#define MAX_INCLUDE_DEPTH  16


@class MulleCppFile;
@class MulleCppTranslationUnit;
struct mulle_cpp_directive;


@protocol MulleCppDelegate < NSObject>

@optional
- (void)     cpp:(MulleCpp *) cpp
 translationUnit:(MulleCppTranslationUnit *) tu
 didParseWarning:(NSString *) warning
            line:(NSUInteger) line
          column:(NSUInteger) column;

- (void)     cpp:(MulleCpp *) cpp
 translationUnit:(MulleCppTranslationUnit *) unit
 willIncludeFile:(MulleCppFile *) file;

- (void)     cpp:(MulleCpp *) cpp
 translationUnit:(MulleCppTranslationUnit *) unit
  didIncludeFile:(MulleCppFile *) file;


- (void)                         cpp:(MulleCpp *) cpp
   translationUnitDidHandleDirective:(MulleCppTranslationUnit *) unit;

@end

//
// This root object represents a preprocessor run for a single
// MulleCppSourceFile. It contains all the macros and include
// path tables. The actual parsing is done with MulleCppTranslationUnit
// which is the superclass of MulleCppSourceFile.
//
@interface MulleCpp : NSObject
{
   NSMutableDictionary       *_macros;
   id                        _input;
   enum MulleCppInputType    _inputType;

   NSFileManager             *_fileManager;
   NSMutableSet              *_onceTable;          // #pragma once
   NSMutableSet              *_importTable;        // used for #import
   NSMutableDictionary       *_ifndefTable;        // used for gcc wrapper

   NSMutableDictionary       *_quoteIncludeTable;  // -iquote
   NSMutableDictionary       *_includeTable;       // -I
   NSMutableDictionary       *_systemIncludeTable; // -isystem etc.

   NSMutableSet              *_builtins;
   NSMutableSet              *_features;
   NSMutableSet              *_attributes;
   NSMutableSet              *_extensions;

@private
   struct
   {
      IMP   didHandleDirective;
      IMP   willIncludeFile;
      IMP   didIncludeFile;
      IMP   didParseWarning;
   } _delegateMethods;
}

@property( assign) NSObject <MulleCppDelegate>  *delegate;

// the current translationUnit is the one being parsed (lexed) currently.
// i.e. the most recently included file
@property( assign) MulleCppTranslationUnit   *currentTranslationUnit;

@property( retain) NSMutableArray   *quoteIncludes;  // -iquote "include" searchpath
@property( retain) NSMutableArray   *includes;       // -I "include" searchpath
@property( retain) NSMutableArray   *systemIncludes; // -isystem builtinSystemIncludes

@property( copy) NSString       *sysroot;
@property( copy) NSString       *currentDirectoryPath;
@property( assign, getter=isDumpingHeaderPaths) BOOL  dumpingHeaderPaths;
@property( assign) BOOL         debugLexer;
@property( assign) BOOL         tokenizesWhitespaceAndComments;
@property( assign) NSUInteger   traceFlags;


/* #define */

- (void) setMacro:(MulleCppMacro *) macro
           forKey:(NSString *) identifier;
- (void) setRetainedMacro:(MulleCppMacro *) macro
                   forKey:(NSString *) identifier;
- (MulleCppMacro *) macroForKey:(NSString *) identifier;
- (void) removeMacroForKey:(NSString *) identifier;  // #undef

// conveniences, using [macro name]
- (void) defineMacro:(MulleCppMacro *) macro;
- (void) undefineMacro:(MulleCppMacro *) macro;

/* parse */

- (void) addToIncludes:(NSString *) path;
- (void) addToQuoteIncludes:(NSString *) path;
- (void) addToSystemIncludes:(NSString *) path;

- (void) setOnceForPath:(NSString *) path;

/* setup */
- (void) addToAttributes:(NSString *) path;
- (void) addToBuiltins:(NSString *) path;
- (void) addToExtensions:(NSString *) path;
- (void) addToFeatures:(NSString *) path;

- (NSSet *) builtins;
- (NSSet *) features;
- (NSSet *) attributes;
- (NSSet *) extensions;


/* callback from translation unit */
- (void) translationUnit:(MulleCppTranslationUnit *) tu
         didParseWarning:(NSString *) warning
                    line:(NSUInteger) line
                  column:(NSUInteger) column;
- (void) translationUnit:(MulleCppTranslationUnit *) unit
         willIncludeFile:(MulleCppFile *) file;
- (void) translationUnit:(MulleCppTranslationUnit *) unit
          didIncludeFile:(MulleCppFile *) file;
- (void) translationUnitDidHandleDirective:(MulleCppTranslationUnit *) tu;

@end
