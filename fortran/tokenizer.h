/*
 * tokenizer.h - Fortran 90 Tokenizer Definitions
 *
 * Hand-written tokenizer supporting both free-form and fixed-form source.
 * Implements yylex() interface for POSIX yacc compatibility.
 */

#ifndef FORTRAN_TOKENIZER_H
#define FORTRAN_TOKENIZER_H

#include <stdio.h>
#include <stdbool.h>

/* ========== Source Form Enumeration ========== */
typedef enum {
    SOURCE_FORM_UNKNOWN,    /* Not yet detected */
    SOURCE_FORM_FREE,       /* Free-form (.f90, .f95, etc.) */
    SOURCE_FORM_FIXED       /* Fixed-form (.f, .for, .ftn) */
} SourceForm;

/* ========== Keyword ID Table ========== */
/* Fortran keywords are NOT reserved - NAME token carries keyword_id */
typedef enum {
    KW_NONE = 0,           /* Not a keyword (pure identifier) */

    /* Program unit keywords */
    KW_PROGRAM,
    KW_END,
    KW_MODULE,
    KW_SUBROUTINE,
    KW_FUNCTION,
    KW_BLOCK,
    KW_DATA,
    KW_CONTAINS,
    KW_INTERFACE,
    KW_ENTRY,
    KW_RESULT,
    KW_RECURSIVE,
    KW_PURE,
    KW_ELEMENTAL,

    /* Type specifiers */
    KW_INTEGER,
    KW_REAL,
    KW_DOUBLE,
    KW_PRECISION,
    KW_COMPLEX,
    KW_CHARACTER,
    KW_LOGICAL,
    KW_TYPE,

    /* Attribute keywords */
    KW_DIMENSION,
    KW_ALLOCATABLE,
    KW_POINTER,
    KW_TARGET,
    KW_SAVE,
    KW_PARAMETER,
    KW_INTENT,
    KW_IN,
    KW_OUT,
    KW_INOUT,
    KW_OPTIONAL,
    KW_EXTERNAL,
    KW_INTRINSIC,
    KW_PUBLIC,
    KW_PRIVATE,
    KW_SEQUENCE,
    KW_KIND,
    KW_LEN,

    /* Specification keywords */
    KW_USE,
    KW_ONLY,
    KW_IMPLICIT,
    KW_NONE_KW,        /* The keyword "NONE" (KW_NONE is used for non-keywords) */
    KW_COMMON,
    KW_EQUIVALENCE,
    KW_NAMELIST,
    KW_FORMAT,
    KW_INCLUDE,

    /* Control flow keywords */
    KW_IF,
    KW_THEN,
    KW_ELSE,
    KW_ELSEIF,
    KW_ENDIF,
    KW_SELECT,
    KW_CASE,
    KW_DEFAULT,
    KW_ENDSELECT,
    KW_DO,
    KW_WHILE,
    KW_ENDDO,
    KW_WHERE,
    KW_ELSEWHERE,
    KW_ENDWHERE,
    KW_FORALL,
    KW_ENDFORALL,

    /* Execution control */
    KW_CALL,
    KW_RETURN,
    KW_STOP,
    KW_PAUSE,
    KW_CONTINUE,
    KW_CYCLE,
    KW_EXIT,
    KW_GOTO,
    KW_GO,
    KW_TO,
    KW_ASSIGN,

    /* I/O keywords */
    KW_READ,
    KW_WRITE,
    KW_PRINT,
    KW_OPEN,
    KW_CLOSE,
    KW_INQUIRE,
    KW_BACKSPACE,
    KW_REWIND,
    KW_ENDFILE,

    /* I/O specifier keywords */
    KW_UNIT,
    KW_FMT,
    KW_NML,
    KW_REC,
    KW_IOSTAT,
    KW_ERR,
    KW_FILE,
    KW_STATUS,
    KW_ACCESS,
    KW_FORM,
    KW_RECL,
    KW_BLANK,
    KW_POSITION,
    KW_ACTION,
    KW_DELIM,
    KW_PAD,
    KW_ADVANCE,
    KW_SIZE,
    KW_EOR,
    KW_EXIST,
    KW_OPENED,
    KW_NUMBER,
    KW_NAMED,
    KW_NAME,
    KW_SEQUENTIAL,
    KW_DIRECT,
    KW_FORMATTED,
    KW_UNFORMATTED,
    KW_NEXTREC,
    KW_READWRITE,
    KW_IOLENGTH,

    /* Memory keywords */
    KW_ALLOCATE,
    KW_DEALLOCATE,
    KW_NULLIFY,
    KW_STAT,

    /* Interface keywords */
    KW_OPERATOR,
    KW_ASSIGNMENT,
    KW_PROCEDURE,

    /* Logical constants (handled as keywords for simplicity) */
    KW_TRUE,
    KW_FALSE,

    KW_COUNT               /* Total keyword count */
} KeywordId;

/* ========== Token Structure ========== */
typedef struct {
    char *str;              /* Identifier string (original case) */
    KeywordId kw;           /* Keyword ID or KW_NONE */
} NameToken;

/* ========== Tokenizer State ========== */
typedef struct {
    /* Input source */
    FILE *input;
    const char *filename;
    SourceForm source_form;

    /* Line buffer (after continuation joining) */
    char *line_buffer;
    int line_buffer_size;
    int line_buffer_len;
    char *cursor;               /* Current position in line_buffer */

    /* Physical line tracking */
    int current_lineno;
    int statement_start_line;   /* Line where current statement began */

    /* State flags */
    bool at_statement_start;
    bool eof_reached;
    bool need_new_statement;

    /* Fixed-form specific */
    int statement_label;        /* Label from columns 1-5 */
    bool have_label;

} TokenizerState;

/* ========== Global State ========== */
extern int yylineno;

/* ========== Public API ========== */

/* Initialize tokenizer for a file */
int tokenizer_init(const char *filename);

/* Initialize tokenizer from stdin */
int tokenizer_init_stdin(void);

/* Clean up tokenizer resources */
void tokenizer_cleanup(void);

/* Get the next token - implements yacc yylex() interface */
int yylex(void);

/* Keyword lookup by normalized (uppercase) name */
KeywordId keyword_lookup(const char *normalized_name);

/* Get keyword name from ID */
const char *keyword_name(KeywordId id);

/* Error reporting */
void yyerror(const char *s);

#endif /* FORTRAN_TOKENIZER_H */
