#include <mulle-cpp-engine/mulle-cpp-engine.h>

#include <string.h>


/*
 * Directive operand and macro-definition constraints.
 *
 * Every case runs once in the C dialect and once in GLSL ES 1.00, and reports
 * whether a diagnostic of severity 2 (error) / severity 1 (warning) was
 * produced. The expectation mirrors GCC: hard errors for identifier operands,
 * duplicate parameters and argument-count mismatches, warnings for extra
 * tokens and for #undef of a predefined macro; the GLSL presets reject the
 * latter two outright.
 */

struct result
{
   int   errors;
   int   warnings;
};


static void   diag_cb( void *baton, const char *file, size_t line,
                       size_t column, int severity, const char *message)
{
   struct result   *r = baton;

   (void) file;
   (void) line;
   (void) column;
   (void) message;

   if( severity >= 2)
      r->errors++;
   else if( severity == 1)
      r->warnings++;
}


static void   check( enum mulle_cpp_dialect_kind kind, const char *kindname,
                     const char *label, const char *text,
                     int want_error, int want_warning)
{
   struct mulle_cpp           *cpp;
   struct mulle_cpp_config    config;
   struct mulle_cpp_token     *token;
   struct result              r;
   int                        ok;

   memset( &config, 0, sizeof( config));
   mulle_cpp_dialect_init( &config.dialect, kind);
   memset( &r, 0, sizeof( r));
   config.callbacks.diagnostic = diag_cb;
   config.callbacks.baton      = &r;

   cpp = mulle_cpp_create( config);
   mulle_cpp_push_source( cpp, label, text, strlen( text));
   while( mulle_cpp_next_token( cpp, &token) == mulle_cpp_ok)
      ;

   /* the engine's own verdict must agree with the callback */


   ok = (r.errors > 0) == (want_error != 0) &&
        (r.warnings > 0) == (want_warning != 0) &&
        (mulle_cpp_has_error( cpp) != 0) == (want_error != 0);

   mulle_printf( "%s/%s: %s\n", kindname, label, ok ? "ok" : "FAIL");
   mulle_cpp_destroy( cpp);
}


static void   both( const char *label, const char *text,
                    int c_error, int c_warning,
                    int glsl_error, int glsl_warning)
{
   check( mulle_cpp_dialect_c, "c", label, text, c_error, c_warning);
   check( mulle_cpp_dialect_glsl_es_100, "glsl", label, text,
          glsl_error, glsl_warning);
}


/* directives that only exist in GLSL, so C cannot be asked about them */
static void   glsl( const char *label, const char *text,
                    int want_error, int want_warning)
{
   check( mulle_cpp_dialect_glsl_es_100, "glsl", label, text,
          want_error, want_warning);
}


int   main( int argc, char *argv[])
{
   /* non-identifier operands are hard errors in both dialects */
   both( "ifdef-non-identifier",
         "#ifdef 1\nfloat x;\n#endif\n", 1, 0, 1, 0);
   both( "ifndef-non-identifier",
         "#ifndef 1\nfloat x;\n#endif\n", 1, 0, 1, 0);
   both( "undef-non-identifier",
         "#undef 123\n", 1, 0, 1, 0);
   both( "undef-dot",
         "#undef foo.bar\n", 0, 1, 1, 0);

   /* trailing tokens: a warning in C, an error in GLSL */
   both( "undef-trailing",
         "#define VAL 2.0\n#undef VAL junk\n", 0, 1, 1, 0);
   both( "endif-trailing",
         "#if 1\nfloat x;\n#endif foobar\n", 0, 1, 1, 0);
   both( "else-trailing",
         "#if 1\n#else foobar 1.231\nfloat x;\n#endif\n", 0, 1, 1, 0);
   both( "ifdef-trailing",
         "#ifdef X foobar\nfloat x;\n#endif\n", 0, 1, 1, 0);

   /* the check must still run when the #endif/#else closes an inactive
    * region, where the directive line is not otherwise lexed */
   both( "endif-trailing-inactive-else",
         "#if 1\n#else\n#endif foobar\n", 0, 1, 1, 0);
   both( "endif-trailing-inactive-ifdef",
         "#ifdef A\n#endif foobar\n", 0, 1, 1, 0);
   both( "else-trailing-inactive",
         "#if 1\n#else foobar\n#endif\n", 0, 1, 1, 0);

   /* #undef of a predefined macro: warning in C, error in GLSL */
   both( "undef-predefined-line",
         "#undef __LINE__\n", 0, 1, 1, 0);
   both( "undef-predefined-file",
         "#undef __FILE__\n", 0, 1, 1, 0);

   /* a duplicate parameter is a hard error in both dialects */
   both( "duplicate-parameter",
         "#define FUNC(a,a) a+a\n", 1, 0, 1, 0);

   /* trailing whitespace or a comment before a comma or the ')' is not part of
    * the parameter name: translation phase 3 turns it into a single space */
   both( "param-trailing-space",
         "#define F(a ,b ,c) (a +b +c)\n"
         "float x = F(1.0, 2.0, 3.0);\n", 0, 0, 0, 0);
   both( "param-trailing-comment",
         "#define F(a/*x*/,b,c) (a +b +c)\n"
         "float x = F(1.0, 2.0, 3.0);\n", 0, 0, 0, 0);
   both( "param-space-before-paren",
         "#define F(a,b,c  ) (a +b +c)\n"
         "float x = F(1.0, 2.0, 3.0);\n", 0, 0, 0, 0);

   /* argument count: hard error in both dialects, in both directions */
   both( "too-many-arguments",
         "#define FUNC(a,b) a+b\nFUNC(1,2,3)\n", 1, 0, 1, 0);
   both( "too-few-arguments",
         "#define FUNC(a,b) a+b\nFUNC(1)\n", 1, 0, 1, 0);

   /* an empty #line operand is a hard error in both dialects */
   both( "empty-line",
         "#line\n", 1, 0, 1, 0);

   /* identical redefinition is legal; a different one is a constraint */
   both( "identical-redefinition",
         "#define A 1\n#define A 1\nA\n", 0, 0, 0, 0);
   both( "identical-redefinition-spacing",
         "#define A 1\n#define A   1\nA\n", 0, 0, 0, 0);
   both( "identical-redefinition-comment",
         "#define A /*x*/ 1\n#define A 1 /*y*/\nA\n", 0, 0, 0, 0);
   both( "identical-redefinition-function",
         "#define F(a,b) a+b\n#define F( a, b)   a+b\nF(1,2)\n", 0, 0, 0, 0);
   both( "different-redefinition",
         "#define A 1\n#define A 2\nA\n", 0, 1, 1, 0);

   /* C11 6.10.3p2 compares the presence of whitespace, not just the tokens:
    * `AAA - 1.0` and `AAA- 1.0` are different definitions */
   both( "different-redefinition-whitespace",
         "#define AAA 2.0\n"
         "#define VALUE (AAA - 1.0)\n"
         "#define VALUE (AAA- 1.0)\n"
         "VALUE\n", 0, 1, 1, 0);
   /* ...but any run of whitespace equals any other, and parameter-list spacing
    * is not part of the comparison */
   both( "identical-redefinition-param-space",
         "#define FUNC(a,b) (a  +b)\n"
         "#define FUNC( a, b ) (a            +b)\n"
         "FUNC(1,2)\n", 0, 0, 0, 0);

   /* an empty replacement list is legal in both dialects */
   both( "empty-function-body",
         "#define VALUE(a)\nVALUE(2.0)\n", 0, 0, 0, 0);

   /*
    * GLSL ES 1.00 restrictions.
    */

   /* undefined identifier in a conditional: error in GLSL, 0 in C */
   both( "undefined-identifier",
         "#if A\nfloat x;\n#endif\n", 0, 0, 1, 0);
   both( "undefined-identifier-not",
         "#if !A\nfloat x;\n#endif\n", 0, 0, 1, 0);
   both( "undefined-identifier-or",
         "#if A || B\nfloat x;\n#endif\n", 0, 0, 1, 0);
   both( "undefined-identifier-mixed",
         "#if 1 - C + (-A || B)\nfloat x;\n#endif\n", 0, 0, 1, 0);
   both( "undefined-identifier-elif",
         "#if 0\nfloat x;\n#elif A\nfloat y;\n#endif\n", 0, 0, 1, 0);

   /* an operand that is not evaluated is exempt in both dialects */
   both( "shortcircuit-or",
         "#if 1 || AAA\nfloat x;\n#endif\n", 0, 0, 0, 0);
   both( "shortcircuit-and",
         "#if 0 && AAA\nfloat x;\n#endif\n", 0, 0, 0, 0);
   both( "shortcircuit-ternary",
         "#if 1 ? 1 : AAA\nfloat x;\n#endif\n", 0, 0, 0, 0);

   /* defined() consumes the identifier, macro names are defined */
   both( "defined-undefined",
         "#if defined(A)\nfloat x;\n#endif\n", 0, 0, 0, 0);
   both( "ifdef-undefined",
         "#ifdef A\nfloat x;\n#endif\n", 0, 0, 0, 0);
   both( "defined-macro",
         "#define A 1\n#if A\nfloat x;\n#endif\n", 0, 0, 0, 0);

   /* an unbalanced replacement list is legal: its parentheses may be closed
    * by the directive line, in both dialects */
   both( "if-unbalanced-parens",
         "#define VAL ((  (4   ) )\n#if VAL) >= 4\nfloat x;\n#endif\n",
         0, 0, 0, 0);

   /* the predefined magic macros are not undefined identifiers */
   glsl( "predefined-line",
         "#if __LINE__\nfloat x;\n#endif\n", 0, 0);
   glsl( "predefined-version",
         "#if __VERSION__\nfloat x;\n#endif\n", 0, 0);
   glsl( "predefined-gl-es",
         "#if GL_ES\nfloat x;\n#endif\n", 0, 0);

   /* #version */
   glsl( "version-ok",
         "#version 100\nfloat x;\n", 0, 0);
   glsl( "version-float",
         "#version 100.0\nfloat x;\n", 1, 0);
   glsl( "version-trailing",
         "#version 100 foobar\nfloat x;\n", 1, 0);
   glsl( "version-unknown",
         "#version 300\nfloat x;\n", 1, 0);
   glsl( "version-missing",
         "#version\nfloat x;\n", 1, 0);
   glsl( "version-after-content",
         "float x;\n#version 100\nfloat y;\n", 1, 0);

   /* #extension */
   glsl( "extension-ok",
         "#extension GL_OES_standard_derivatives : enable\nfloat x;\n", 0, 0);
   glsl( "extension-all-warn",
         "#extension all : warn\nfloat x;\n", 0, 0);
   glsl( "extension-missing-name",
         "#extension\nfloat x;\n", 1, 0);
   glsl( "extension-invalid-name",
         "#extension 2 : all\nfloat x;\n", 1, 0);
   glsl( "extension-missing-colon",
         "#extension all\nfloat x;\n", 1, 0);
   glsl( "extension-semicolon",
         "#extension all ;\nfloat x;\n", 1, 0);
   glsl( "extension-missing-behavior",
         "#extension all :\nfloat x;\n", 1, 0);
   glsl( "extension-invalid-behavior",
         "#extension all : WARN\nfloat x;\n", 1, 0);
   glsl( "extension-all-require",
         "#extension all : require\nfloat x;\n", 1, 0);
   glsl( "extension-after-content",
         "float x;\n#extension all : warn\nfloat y;\n", 1, 0);
   glsl( "extension-trailing",
         "#extension GL_OES_standard_derivatives : enable junk\nfloat x;\n",
         1, 0);

   /* a macro name prefixed with GL_ is reserved in GLSL */
   glsl( "define-gl-prefix",
         "#define GL_VALUE 1.0\nfloat x;\n", 1, 0);

   /* __FILE__ is the decimal source-string number, not a quoted name */
   glsl( "file-integer-default",
         "float x = float( __FILE__);\n", 0, 0);
   glsl( "line-source-string",
         "#line 234 10\nfloat x = float( __FILE__);\n", 0, 0);
   /* the second operand must be an integer with nothing after it */
   glsl( "line-non-integer-source-string",
         "#line 22 1.234\nfloat x;\n", 1, 0);
   glsl( "line-trailing",
         "#line 233 10 2\nfloat x;\n", 1, 0);
   glsl( "line-trailing-junk",
         "#line 233 10 junk\nfloat x;\n", 1, 0);

   return( 0);
}
