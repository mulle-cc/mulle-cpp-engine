// prefer a local MulleCpp over one in import.h
#ifdef __has_include
# if __has_include( "MulleCpp.h")
#  import "MulleCpp.h"
# endif
#endif

// we wan't "import.h" always anyway
#import "import.h"


@class MulleCppHeaderFile;
@class MulleCppSourceFile;


/*
 * How to find builtin paths:
 *
 *  cpp -v /dev/null -o /dev/null 2>&1 | \
 *    sed -e '1,/^#include </d;/^End of search list/,$d' \
 *        -e 's/^[ \t]* //' # remove space after *
 *
 */
@interface MulleCpp( File)

// quite the same as includeQuoteFileNamed:
- (MulleCppSourceFile *) sourceFileNamed:(NSString *) string;

// this is used for "", added with -iquote
// will return NSNull if file has already been included or imported and
// can be safely not included again
- (MulleCppHeaderFile *) includeQuoteFileNamed:(NSString *) string;
- (MulleCppHeaderFile *) importQuoteFileNamed:(NSString *) string;

// this is used for <>, added with -I and -isystem
- (MulleCppHeaderFile *) includeLozengeFileNamed:(NSString *) string;
- (MulleCppHeaderFile *) importLozengeFileNamed:(NSString *) string;


// search for <> absolute path
- (NSString *) pathOfLozengeFileNamed:(NSString *) name
                       isSystemHeader:(BOOL *) isSystemHeader;
// search for "" absolute path
- (NSString *) pathOfQuoteFileNamed:(NSString *) name
                     isSystemHeader:(BOOL *) isSystemHeader;

@end


/* gcc works like this and we try to clone this behaviour:
 *
 * 1)   For the quote form of the include directive, the directory of the
 *      current file is searched first.
 * 2)   For the quote form of the include directive, the directories specified
 *      by -iquote options are searched in left-to-right order, as they appear
 *      on the command line.
 *      NOTE: since its left to right its a simple append
 * 3)   Directories specified with -I options are scanned in left-to-right order.
 *
 * // The following files are marked as "system" files which, mean their
 * // warnings are suppressed!
 *
 * 4)   Directories specified with -isystem options are scanned in
 *      left-to-right order.
 *      NOTE: this cann't be accomplished by prepending, since the order is
 *            wrong
 * 5)   Standard system directories are scanned.
 * 6)   Directories specified with -idirafter options are scanned in
 *      left-to-right order.
 *      NOTE: simply append to _systemIncludes
 */