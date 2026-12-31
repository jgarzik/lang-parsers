/*
 * tokenizer.h - Fortran 90 hand-written tokenizer definitions
 *
 * Supports both free-form (.f90) and fixed-form (.f) source forms with
 * continuation joining, semicolon statement splitting, and A. H. J. Sale
 * (1971) statement-head classification for unreserved keywords.
 */

#ifndef FORTRAN_TOKENIZER_H
#define FORTRAN_TOKENIZER_H

#include <stdbool.h>
#include <stdio.h>

typedef enum {
    SOURCE_FORM_UNKNOWN,
    SOURCE_FORM_FREE,
    SOURCE_FORM_FIXED
} SourceForm;

typedef enum {
    KW_NONE = 0,
    /* Program units */
    KW_PROGRAM, KW_END, KW_MODULE, KW_SUBROUTINE, KW_FUNCTION,
    KW_BLOCK, KW_DATA, KW_CONTAINS, KW_INTERFACE, KW_ENTRY,
    KW_RESULT, KW_RECURSIVE,
    /* Types */
    KW_INTEGER, KW_REAL, KW_DOUBLE, KW_PRECISION, KW_COMPLEX,
    KW_CHARACTER, KW_LOGICAL, KW_TYPE,
    /* Attributes */
    KW_DIMENSION, KW_ALLOCATABLE, KW_POINTER, KW_TARGET, KW_SAVE,
    KW_PARAMETER, KW_INTENT, KW_IN, KW_OUT, KW_INOUT, KW_OPTIONAL,
    KW_EXTERNAL, KW_INTRINSIC, KW_PUBLIC, KW_PRIVATE, KW_SEQUENCE,
    KW_KIND, KW_LEN,
    /* Specifications */
    KW_USE, KW_ONLY, KW_IMPLICIT, KW_NONE_KW, KW_COMMON,
    KW_EQUIVALENCE, KW_NAMELIST, KW_FORMAT, KW_INCLUDE,
    /* Control flow */
    KW_IF, KW_THEN, KW_ELSE, KW_ELSEIF, KW_ENDIF,
    KW_SELECT, KW_CASE, KW_DEFAULT, KW_ENDSELECT,
    KW_DO, KW_WHILE, KW_ENDDO,
    KW_WHERE, KW_ELSEWHERE, KW_ENDWHERE,
    /* Execution */
    KW_CALL, KW_RETURN, KW_STOP, KW_PAUSE, KW_CONTINUE,
    KW_CYCLE, KW_EXIT, KW_GOTO, KW_GO, KW_TO, KW_ASSIGN,
    /* I/O */
    KW_READ, KW_WRITE, KW_PRINT, KW_OPEN, KW_CLOSE,
    KW_INQUIRE, KW_BACKSPACE, KW_REWIND, KW_ENDFILE,
    /* Memory */
    KW_ALLOCATE, KW_DEALLOCATE, KW_NULLIFY, KW_STAT,
    /* Interface */
    KW_OPERATOR, KW_ASSIGNMENT, KW_PROCEDURE,
    KW_COUNT
} KeywordId;

typedef struct {
    char *str;
    KeywordId kw;
} NameToken;

extern int lex_lineno;
extern const char *lex_filename;
extern int lex_errors;

int tokenizer_init(const char *filename, SourceForm forced_form);
int tokenizer_init_stdin(SourceForm forced_form);
void tokenizer_cleanup(void);
int yylex(void);
KeywordId keyword_lookup(const char *normalized_name);
void yyerror(const char *s);

#endif /* FORTRAN_TOKENIZER_H */
