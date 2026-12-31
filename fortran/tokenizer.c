/*
 * tokenizer.c - Fortran 90 Hand-Written Tokenizer
 *
 * Implements a hand-written tokenizer for Fortran 90 supporting both
 * free-form and fixed-form source. Provides yylex() interface for yacc.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <stdbool.h>
#include "tokenizer.h"
#include "ast.h"
#include "y.tab.h"

/* Forward declaration for yacc-generated parser */
extern int yyparse(void);

/* ========== Global State ========== */
static TokenizerState g_state;
int lex_lineno = 1;
extern YYSTYPE yylval;

/* Pending token for multi-token sequences (e.g., FORMAT followed by spec) */
static int pending_token = 0;
static char *pending_sval = NULL;

/* Parsed AST root */
AstNode *parsed_ast = NULL;

/* ========== Constants ========== */
#define MAX_LINE_LENGTH     256
#define BUFFER_SIZE         65536
#define MAX_IDENT_LENGTH    63

/* ========== Keyword Table ========== */
typedef struct {
    const char *name;       /* Uppercase keyword */
    KeywordId id;
} KeywordEntry;

/* Sorted alphabetically for binary search */
static const KeywordEntry keyword_table[] = {
    {"ACCESS", KW_ACCESS},
    {"ACTION", KW_ACTION},
    {"ADVANCE", KW_ADVANCE},
    {"ALLOCATABLE", KW_ALLOCATABLE},
    {"ALLOCATE", KW_ALLOCATE},
    {"ASSIGN", KW_ASSIGN},
    {"ASSIGNMENT", KW_ASSIGNMENT},
    {"BACKSPACE", KW_BACKSPACE},
    {"BLANK", KW_BLANK},
    {"BLOCK", KW_BLOCK},
    {"CALL", KW_CALL},
    {"CASE", KW_CASE},
    {"CHARACTER", KW_CHARACTER},
    {"CLOSE", KW_CLOSE},
    {"COMMON", KW_COMMON},
    {"COMPLEX", KW_COMPLEX},
    {"CONTAINS", KW_CONTAINS},
    {"CONTINUE", KW_CONTINUE},
    {"CYCLE", KW_CYCLE},
    {"DATA", KW_DATA},
    {"DEALLOCATE", KW_DEALLOCATE},
    {"DEFAULT", KW_DEFAULT},
    {"DELIM", KW_DELIM},
    {"DIMENSION", KW_DIMENSION},
    {"DIRECT", KW_DIRECT},
    {"DO", KW_DO},
    {"DOUBLE", KW_DOUBLE},
    {"ELSE", KW_ELSE},
    {"ELSEIF", KW_ELSEIF},
    {"ELSEWHERE", KW_ELSEWHERE},
    {"END", KW_END},
    {"ENDDO", KW_ENDDO},
    {"ENDFILE", KW_ENDFILE},
    {"ENDIF", KW_ENDIF},
    {"ENDSELECT", KW_ENDSELECT},
    {"ENDWHERE", KW_ENDWHERE},
    {"ENTRY", KW_ENTRY},
    {"EOR", KW_EOR},
    {"EQUIVALENCE", KW_EQUIVALENCE},
    {"ERR", KW_ERR},
    {"EXIST", KW_EXIST},
    {"EXIT", KW_EXIT},
    {"EXTERNAL", KW_EXTERNAL},
    {"FALSE", KW_FALSE},
    {"FILE", KW_FILE},
    {"FMT", KW_FMT},
    {"FORM", KW_FORM},
    {"FORMAT", KW_FORMAT},
    {"FORMATTED", KW_FORMATTED},
    {"FUNCTION", KW_FUNCTION},
    {"GO", KW_GO},
    {"GOTO", KW_GOTO},
    {"IF", KW_IF},
    {"IMPLICIT", KW_IMPLICIT},
    {"IN", KW_IN},
    {"INCLUDE", KW_INCLUDE},
    {"INOUT", KW_INOUT},
    {"INQUIRE", KW_INQUIRE},
    {"INTEGER", KW_INTEGER},
    {"INTENT", KW_INTENT},
    {"INTERFACE", KW_INTERFACE},
    {"INTRINSIC", KW_INTRINSIC},
    {"IOLENGTH", KW_IOLENGTH},
    {"IOSTAT", KW_IOSTAT},
    {"KIND", KW_KIND},
    {"LEN", KW_LEN},
    {"LOGICAL", KW_LOGICAL},
    {"MODULE", KW_MODULE},
    {"NAME", KW_NAME},
    {"NAMED", KW_NAMED},
    {"NAMELIST", KW_NAMELIST},
    {"NEXTREC", KW_NEXTREC},
    {"NML", KW_NML},
    {"NONE", KW_NONE_KW},
    {"NULLIFY", KW_NULLIFY},
    {"NUMBER", KW_NUMBER},
    {"ONLY", KW_ONLY},
    {"OPEN", KW_OPEN},
    {"OPENED", KW_OPENED},
    {"OPERATOR", KW_OPERATOR},
    {"OPTIONAL", KW_OPTIONAL},
    {"OUT", KW_OUT},
    {"PAD", KW_PAD},
    {"PARAMETER", KW_PARAMETER},
    {"PAUSE", KW_PAUSE},
    {"POINTER", KW_POINTER},
    {"POSITION", KW_POSITION},
    {"PRECISION", KW_PRECISION},
    {"PRINT", KW_PRINT},
    {"PRIVATE", KW_PRIVATE},
    {"PROCEDURE", KW_PROCEDURE},
    {"PROGRAM", KW_PROGRAM},
    {"PUBLIC", KW_PUBLIC},
    {"READ", KW_READ},
    {"READWRITE", KW_READWRITE},
    {"REAL", KW_REAL},
    {"REC", KW_REC},
    {"RECL", KW_RECL},
    {"RECURSIVE", KW_RECURSIVE},
    {"RESULT", KW_RESULT},
    {"RETURN", KW_RETURN},
    {"REWIND", KW_REWIND},
    {"SAVE", KW_SAVE},
    {"SELECT", KW_SELECT},
    {"SEQUENCE", KW_SEQUENCE},
    {"SEQUENTIAL", KW_SEQUENTIAL},
    {"SIZE", KW_SIZE},
    {"STAT", KW_STAT},
    {"STATUS", KW_STATUS},
    {"STOP", KW_STOP},
    {"SUBROUTINE", KW_SUBROUTINE},
    {"TARGET", KW_TARGET},
    {"THEN", KW_THEN},
    {"TO", KW_TO},
    {"TRUE", KW_TRUE},
    {"TYPE", KW_TYPE},
    {"UNFORMATTED", KW_UNFORMATTED},
    {"UNIT", KW_UNIT},
    {"USE", KW_USE},
    {"WHERE", KW_WHERE},
    {"WHILE", KW_WHILE},
    {"WRITE", KW_WRITE},
};

static const int keyword_count = sizeof(keyword_table) / sizeof(keyword_table[0]);

/* ========== Helper Functions ========== */

static inline bool is_letter(int c) {
    return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z');
}

static inline bool is_digit(int c) {
    return c >= '0' && c <= '9';
}

static inline bool is_ident_char(int c) {
    return is_letter(c) || is_digit(c) || c == '_';
}

static inline bool is_whitespace(int c) {
    return c == ' ' || c == '\t';
}

static char to_upper(char c) {
    if (c >= 'a' && c <= 'z') return c - 'a' + 'A';
    return c;
}

/* ========== Keyword Lookup (Binary Search) ========== */

KeywordId keyword_lookup(const char *normalized_name) {
    int low = 0, high = keyword_count - 1;

    while (low <= high) {
        int mid = (low + high) / 2;
        int cmp = strcmp(normalized_name, keyword_table[mid].name);
        if (cmp == 0) {
            return keyword_table[mid].id;
        } else if (cmp < 0) {
            high = mid - 1;
        } else {
            low = mid + 1;
        }
    }
    return KW_NONE;
}

const char *keyword_name(KeywordId id) {
    for (int i = 0; i < keyword_count; i++) {
        if (keyword_table[i].id == id) {
            return keyword_table[i].name;
        }
    }
    return "UNKNOWN";
}

/* ========== Source Form Detection ========== */

static SourceForm detect_source_form(const char *filename) {
    if (!filename) return SOURCE_FORM_FREE;

    const char *ext = strrchr(filename, '.');
    if (!ext) return SOURCE_FORM_FREE;

    /* Normalize extension to lowercase */
    char ext_lower[8];
    int i;
    for (i = 0; ext[i] && i < 7; i++) {
        ext_lower[i] = tolower((unsigned char)ext[i]);
    }
    ext_lower[i] = '\0';

    /* Free-form extensions */
    if (strcmp(ext_lower, ".f90") == 0 ||
        strcmp(ext_lower, ".f95") == 0 ||
        strcmp(ext_lower, ".f03") == 0 ||
        strcmp(ext_lower, ".f08") == 0) {
        return SOURCE_FORM_FREE;
    }

    /* Fixed-form extensions */
    if (strcmp(ext_lower, ".f") == 0 ||
        strcmp(ext_lower, ".for") == 0 ||
        strcmp(ext_lower, ".ftn") == 0 ||
        strcmp(ext_lower, ".fpp") == 0) {
        return SOURCE_FORM_FIXED;
    }

    return SOURCE_FORM_FREE;
}

/* ========== Line Reading ========== */

static int read_physical_line(char *buf, int bufsize) {
    int len = 0;
    int c;

    while ((c = fgetc(g_state.input)) != EOF) {
        if (c == '\n') {
            break;
        }
        if (c == '\r') {
            int next = fgetc(g_state.input);
            if (next != '\n' && next != EOF) {
                ungetc(next, g_state.input);
            }
            break;
        }
        if (len < bufsize - 1) {
            buf[len++] = (char)c;
        }
    }

    if (c == EOF && len == 0) {
        return -1;
    }

    buf[len] = '\0';
    return len;
}

/* ========== Free-Form Statement Reader ========== */

static bool read_free_form_statement(void) {
    char phys_line[MAX_LINE_LENGTH + 1];
    bool first_line = true;
    bool expecting_continuation = false;

    g_state.line_buffer_len = 0;
    g_state.statement_start_line = g_state.current_lineno;

    while (1) {
        int len = read_physical_line(phys_line, sizeof(phys_line));
        if (len < 0) {
            if (g_state.line_buffer_len == 0) {
                g_state.eof_reached = true;
                return false;
            }
            break;
        }
        g_state.current_lineno++;

        /* Find start of content (skip leading whitespace) */
        char *start = phys_line;
        while (*start == ' ' || *start == '\t') start++;

        /* Skip leading '&' on continuation lines */
        if (!first_line && expecting_continuation && *start == '&') {
            start++;
        }

        /* Skip blank lines */
        if (*start == '\0' || *start == '\n') {
            if (expecting_continuation) continue;
            if (first_line) continue;
            break;
        }

        /* Skip comment lines */
        if (*start == '!') {
            if (expecting_continuation) continue;
            if (first_line) continue;
            break;
        }

        /* Find end of content (before comment) */
        char *end = start;
        bool in_string = false;
        char string_delim = 0;

        for (char *p = start; *p && *p != '\n'; p++) {
            if (in_string) {
                if (*p == string_delim) {
                    if (*(p+1) == string_delim) {
                        p++;  /* Doubled quote */
                    } else {
                        in_string = false;
                    }
                }
                end = p + 1;
            } else {
                if (*p == '\'' || *p == '"') {
                    in_string = true;
                    string_delim = *p;
                    end = p + 1;
                } else if (*p == '!') {
                    break;
                } else if (*p != ' ' && *p != '\t') {
                    end = p + 1;
                }
            }
        }

        /* Check for continuation marker '&' at end */
        expecting_continuation = false;
        char *amp = end - 1;
        while (amp >= start && (*amp == ' ' || *amp == '\t')) amp--;
        if (amp >= start && *amp == '&') {
            expecting_continuation = true;
            end = amp;
        }

        /* Append content to statement buffer */
        int content_len = end - start;
        if (g_state.line_buffer_len + content_len + 2 >= g_state.line_buffer_size) {
            g_state.line_buffer_size = g_state.line_buffer_size * 2;
            g_state.line_buffer = realloc(g_state.line_buffer, g_state.line_buffer_size);
        }

        if (content_len > 0) {
            /* Add space separator between continuation lines */
            if (!first_line && g_state.line_buffer_len > 0) {
                g_state.line_buffer[g_state.line_buffer_len++] = ' ';
            }
            memcpy(g_state.line_buffer + g_state.line_buffer_len, start, content_len);
            g_state.line_buffer_len += content_len;
        }

        first_line = false;

        if (!expecting_continuation) {
            break;
        }
    }

    g_state.line_buffer[g_state.line_buffer_len] = '\0';
    g_state.cursor = g_state.line_buffer;
    g_state.at_statement_start = true;
    return true;
}

/* ========== Fixed-Form Statement Reader ========== */

static bool read_fixed_form_statement(void) {
    char phys_line[MAX_LINE_LENGTH + 1];
    bool first_line = true;

    g_state.line_buffer_len = 0;
    g_state.statement_start_line = g_state.current_lineno;
    g_state.have_label = false;
    g_state.statement_label = 0;

    while (1) {
        int len = read_physical_line(phys_line, sizeof(phys_line));
        if (len < 0) {
            if (g_state.line_buffer_len == 0) {
                g_state.eof_reached = true;
                return false;
            }
            break;
        }
        g_state.current_lineno++;

        /* Pad short lines with spaces */
        while (len < 72 && len < MAX_LINE_LENGTH) {
            phys_line[len++] = ' ';
        }
        phys_line[len] = '\0';

        /* Check for comment line (C, c, *, ! in column 1) */
        if (len > 0) {
            char c1 = phys_line[0];
            if (c1 == 'C' || c1 == 'c' || c1 == '*' || c1 == '!') {
                continue;
            }
        }

        /* Check for blank line */
        bool all_blank = true;
        for (int i = 0; i < len && i < 72; i++) {
            if (phys_line[i] != ' ' && phys_line[i] != '\t') {
                all_blank = false;
                break;
            }
        }
        if (all_blank) continue;

        /* Check for continuation (column 6 non-blank, non-zero) */
        bool is_continuation = false;
        if (len >= 6) {
            char col6 = phys_line[5];
            if (col6 != ' ' && col6 != '0') {
                is_continuation = true;
            }
        }

        if (first_line) {
            /* Parse label from columns 1-5 */
            char label_str[6] = {0};
            for (int i = 0; i < 5 && i < len; i++) {
                label_str[i] = phys_line[i];
            }
            label_str[5] = '\0';

            for (int i = 0; i < 5; i++) {
                if (label_str[i] != ' ') {
                    g_state.have_label = true;
                    break;
                }
            }
            if (g_state.have_label) {
                g_state.statement_label = atoi(label_str);
            }
            first_line = false;
        } else {
            if (!is_continuation) {
                /* New statement - we need to handle this */
                /* For now, just break */
                break;
            }
        }

        /* Extract statement text from columns 7-72 */
        int stmt_start = (len >= 7) ? 6 : len;
        int stmt_end = (len > 72) ? 72 : len;

        /* Trim trailing spaces */
        while (stmt_end > stmt_start && phys_line[stmt_end - 1] == ' ') {
            stmt_end--;
        }

        /* Handle inline comments (!) */
        bool in_string = false;
        char string_delim = 0;
        for (int i = stmt_start; i < stmt_end; i++) {
            char c = phys_line[i];
            if (in_string) {
                if (c == string_delim) {
                    if (i + 1 < stmt_end && phys_line[i+1] == string_delim) {
                        i++;
                    } else {
                        in_string = false;
                    }
                }
            } else {
                if (c == '\'' || c == '"') {
                    in_string = true;
                    string_delim = c;
                } else if (c == '!') {
                    stmt_end = i;
                    break;
                }
            }
        }

        /* Append to buffer */
        int content_len = stmt_end - stmt_start;
        if (g_state.line_buffer_len + content_len + 2 >= g_state.line_buffer_size) {
            g_state.line_buffer_size = g_state.line_buffer_size * 2;
            g_state.line_buffer = realloc(g_state.line_buffer, g_state.line_buffer_size);
        }

        if (content_len > 0) {
            memcpy(g_state.line_buffer + g_state.line_buffer_len,
                   phys_line + stmt_start, content_len);
            g_state.line_buffer_len += content_len;
        }

        /* In fixed-form, continuation is indicated by column 6 of NEXT line.
         * For simplicity, we return after each statement line.
         * Full continuation support would require lookahead or buffering. */
        if (!is_continuation) {
            break;
        }
    }

    g_state.line_buffer[g_state.line_buffer_len] = '\0';
    g_state.cursor = g_state.line_buffer;
    g_state.at_statement_start = true;
    return true;
}

/* ========== Token Scanners ========== */

/* Forward declaration */
static int scan_format_spec(void);

static int scan_identifier(void) {
    char *start = g_state.cursor;

    if (!is_letter(*g_state.cursor)) {
        return 0;
    }

    while (is_ident_char(*g_state.cursor)) {
        g_state.cursor++;
    }

    int len = g_state.cursor - start;
    if (len > MAX_IDENT_LENGTH) len = MAX_IDENT_LENGTH;

    char *text = malloc(len + 1);
    memcpy(text, start, len);
    text[len] = '\0';

    /* Normalize to uppercase for keyword matching */
    char *normalized = malloc(len + 1);
    for (int i = 0; i < len; i++) {
        normalized[i] = to_upper(text[i]);
    }
    normalized[len] = '\0';

    KeywordId kid = keyword_lookup(normalized);

    yylval.name.str = text;
    yylval.name.kw = kid;
    free(normalized);

    /* Return distinct tokens for certain keywords to help the parser */
    switch (kid) {
    case KW_PROGRAM:    return KW_PROGRAM_TOK;
    case KW_END:        return KW_END_TOK;
    case KW_INTEGER:    return KW_INTEGER_TOK;
    case KW_REAL:       return KW_REAL_TOK;
    case KW_DOUBLE:     return KW_DOUBLE_TOK;
    case KW_PRECISION:  return KW_PRECISION_TOK;
    case KW_COMPLEX:    return KW_COMPLEX_TOK;
    case KW_CHARACTER:  return KW_CHARACTER_TOK;
    case KW_LOGICAL:    return KW_LOGICAL_TOK;
    case KW_IMPLICIT:   return KW_IMPLICIT_TOK;
    case KW_NONE_KW:    return KW_NONE_TOK;
    case KW_IF:         return KW_IF_TOK;
    case KW_THEN:       return KW_THEN_TOK;
    case KW_ELSE:       return KW_ELSE_TOK;
    case KW_ELSEIF:     return KW_ELSEIF_TOK;
    case KW_ENDIF:      return KW_ENDIF_TOK;
    case KW_DO:         return KW_DO_TOK;
    case KW_WHILE:      return KW_WHILE_TOK;
    case KW_ENDDO:      return KW_ENDDO_TOK;
    case KW_PRINT:      return KW_PRINT_TOK;
    case KW_CALL:       return KW_CALL_TOK;
    case KW_CONTINUE:   return KW_CONTINUE_TOK;
    case KW_CYCLE:      return KW_CYCLE_TOK;
    case KW_EXIT:       return KW_EXIT_TOK;
    case KW_RETURN:     return KW_RETURN_TOK;
    case KW_STOP:       return KW_STOP_TOK;
    case KW_PARAMETER:  return KW_PARAMETER_TOK;
    case KW_ALLOCATABLE: return KW_ALLOCATABLE_TOK;
    case KW_POINTER:    return KW_POINTER_TOK;
    case KW_TARGET:     return KW_TARGET_TOK;
    case KW_SAVE:       return KW_SAVE_TOK;
    case KW_INTENT:     return KW_INTENT_TOK;
    case KW_IN:         return KW_IN_TOK;
    case KW_OUT:        return KW_OUT_TOK;
    case KW_INOUT:      return KW_INOUT_TOK;
    case KW_OPTIONAL:   return KW_OPTIONAL_TOK;
    case KW_DIMENSION:  return KW_DIMENSION_TOK;
    case KW_KIND:       return KW_KIND_TOK;
    case KW_LEN:        return KW_LEN_TOK;
    /* Phase 1: SUBROUTINE/FUNCTION */
    case KW_SUBROUTINE: return KW_SUBROUTINE_TOK;
    case KW_FUNCTION:   return KW_FUNCTION_TOK;
    case KW_CONTAINS:   return KW_CONTAINS_TOK;
    case KW_RESULT:     return KW_RESULT_TOK;
    case KW_RECURSIVE:  return KW_RECURSIVE_TOK;
    /* Phase 2: I/O */
    case KW_READ:       return KW_READ_TOK;
    case KW_WRITE:      return KW_WRITE_TOK;
    case KW_OPEN:       return KW_OPEN_TOK;
    case KW_CLOSE:      return KW_CLOSE_TOK;
    case KW_INQUIRE:    return KW_INQUIRE_TOK;
    case KW_BACKSPACE:  return KW_BACKSPACE_TOK;
    case KW_REWIND:     return KW_REWIND_TOK;
    case KW_ENDFILE:    return KW_ENDFILE_TOK;
    case KW_FORMAT: {
        /* After FORMAT keyword, scan the format spec as a blob */
        int fmt_tok = scan_format_spec();
        if (fmt_tok == FORMAT_SPEC) {
            /* Store format spec for next yylex call */
            pending_token = FORMAT_SPEC;
            pending_sval = yylval.sval;
        }
        return KW_FORMAT_TOK;
    }
    /* Phase 3: MODULE/USE */
    case KW_MODULE:     return KW_MODULE_TOK;
    case KW_USE:        return KW_USE_TOK;
    case KW_ONLY:       return KW_ONLY_TOK;
    case KW_INTERFACE:  return KW_INTERFACE_TOK;
    case KW_PROCEDURE:  return KW_PROCEDURE_TOK;
    /* Phase 4: Control flow */
    case KW_SELECT:     return KW_SELECT_TOK;
    case KW_CASE:       return KW_CASE_TOK;
    case KW_DEFAULT:    return KW_DEFAULT_TOK;
    case KW_ENDSELECT:  return KW_ENDSELECT_TOK;
    case KW_WHERE:      return KW_WHERE_TOK;
    case KW_ELSEWHERE:  return KW_ELSEWHERE_TOK;
    case KW_ENDWHERE:   return KW_ENDWHERE_TOK;
    case KW_GOTO:       return KW_GOTO_TOK;
    case KW_GO:         return KW_GO_TOK;
    case KW_TO:         return KW_TO_TOK;
    case KW_PAUSE:      return KW_PAUSE_TOK;
    /* Phase 5: Declaration */
    case KW_TYPE:       return KW_TYPE_TOK;
    case KW_SEQUENCE:   return KW_SEQUENCE_TOK;
    case KW_DATA:       return KW_DATA_TOK;
    case KW_COMMON:     return KW_COMMON_TOK;
    case KW_EQUIVALENCE: return KW_EQUIVALENCE_TOK;
    case KW_NAMELIST:   return KW_NAMELIST_TOK;
    case KW_EXTERNAL:   return KW_EXTERNAL_TOK;
    case KW_INTRINSIC:  return KW_INTRINSIC_TOK;
    case KW_PUBLIC:     return KW_PUBLIC_TOK;
    case KW_PRIVATE:    return KW_PRIVATE_TOK;
    /* Phase 6: Memory management */
    case KW_ALLOCATE:   return KW_ALLOCATE_TOK;
    case KW_DEALLOCATE: return KW_DEALLOCATE_TOK;
    case KW_NULLIFY:    return KW_NULLIFY_TOK;
    case KW_STAT:       return KW_STAT_TOK;
    /* Phase 7: Program units */
    case KW_BLOCK:      return KW_BLOCK_TOK;
    case KW_ENTRY:      return KW_ENTRY_TOK;
    case KW_OPERATOR:   return KW_OPERATOR_TOK;
    case KW_ASSIGNMENT: return KW_ASSIGNMENT_TOK;
    case KW_ASSIGN:     return KW_ASSIGN_TOK;
    case KW_INCLUDE:    return KW_INCLUDE_TOK;
    default:            return NAME;
    }
}

/* Scan a number (integer or real literal)
 * Fortran number formats:
 *   Integer: 123, 123_8, 123_long
 *   Real: 3.14, .5, 5., 1e10, 1.5e-20, 1d10, 1.5d+20
 *   Real with kind: 3.14_8, 1e10_real64
 */
static int scan_number(void) {
    char *start = g_state.cursor;
    bool has_dot = false;
    bool has_exp = false;

    /* Scan integer part */
    while (is_digit(*g_state.cursor)) {
        g_state.cursor++;
    }

    /* Check for decimal point */
    if (*g_state.cursor == '.') {
        /* Make sure it's not a dot operator like .AND. */
        char next = *(g_state.cursor + 1);
        if (is_digit(next) || to_upper(next) == 'E' || to_upper(next) == 'D') {
            has_dot = true;
            g_state.cursor++;
            /* Scan fractional part */
            while (is_digit(*g_state.cursor)) {
                g_state.cursor++;
            }
        } else if (!is_letter(next)) {
            /* Trailing dot like "5." */
            has_dot = true;
            g_state.cursor++;
        }
    }

    /* Check for exponent (E or D) */
    char exp_char = to_upper(*g_state.cursor);
    if (exp_char == 'E' || exp_char == 'D') {
        char *exp_start = g_state.cursor;
        g_state.cursor++;
        /* Optional sign */
        if (*g_state.cursor == '+' || *g_state.cursor == '-') {
            g_state.cursor++;
        }
        /* Must have at least one digit after exponent */
        if (is_digit(*g_state.cursor)) {
            has_exp = true;
            while (is_digit(*g_state.cursor)) {
                g_state.cursor++;
            }
        } else {
            /* Not a valid exponent, backtrack */
            g_state.cursor = exp_start;
        }
    }

    /* Extract the number text */
    int len = g_state.cursor - start;
    char *text = malloc(len + 1);
    memcpy(text, start, len);
    text[len] = '\0';

    /* Check for kind selector (_kind) */
    if (*g_state.cursor == '_') {
        g_state.cursor++;
        /* Kind can be integer or name */
        if (is_digit(*g_state.cursor)) {
            while (is_digit(*g_state.cursor)) {
                g_state.cursor++;
            }
        } else if (is_letter(*g_state.cursor)) {
            while (is_ident_char(*g_state.cursor)) {
                g_state.cursor++;
            }
        }
        /* For now, we ignore the kind selector value */
    }

    if (has_dot || has_exp) {
        yylval.dval = strtod(text, NULL);
        free(text);
        return REAL_LIT;
    } else {
        yylval.ival = strtoll(text, NULL, 10);
        free(text);
        return INT_LIT;
    }
}

/* Scan a character literal (single or double quoted)
 * Fortran uses doubled quotes for escaping: 'It''s' -> It's
 */
static int scan_string(char delim) {
    g_state.cursor++;  /* Skip opening quote */

    /* Calculate length and check for doubled quotes */
    int len = 0;
    char *p = g_state.cursor;
    while (*p && *p != '\n') {
        if (*p == delim) {
            if (*(p + 1) == delim) {
                p += 2;  /* Doubled quote */
                len++;
            } else {
                break;  /* End of string */
            }
        } else {
            p++;
            len++;
        }
    }

    /* Build the string with doubled quotes collapsed */
    char *text = malloc(len + 1);
    int i = 0;
    while (g_state.cursor < p) {
        if (*g_state.cursor == delim && *(g_state.cursor + 1) == delim) {
            text[i++] = delim;
            g_state.cursor += 2;
        } else {
            text[i++] = *g_state.cursor;
            g_state.cursor++;
        }
    }
    text[i] = '\0';

    /* Skip closing quote */
    if (*g_state.cursor == delim) {
        g_state.cursor++;
    }

    /* Check for kind selector */
    if (*g_state.cursor == '_') {
        g_state.cursor++;
        while (is_ident_char(*g_state.cursor)) {
            g_state.cursor++;
        }
    }

    yylval.sval = text;
    return CHAR_LIT;
}

/* Scan a BOZ literal: B'101', O'777', Z'FF'
 * Also handles alternate form: B"101"
 */
static int scan_boz(char base) {
    g_state.cursor++;  /* Skip B/O/Z */
    char delim = *g_state.cursor;
    if (delim != '\'' && delim != '"') {
        /* Not a BOZ literal, backtrack */
        g_state.cursor--;
        return -1;
    }
    g_state.cursor++;  /* Skip opening quote */

    char *start = g_state.cursor;
    while (*g_state.cursor && *g_state.cursor != delim && *g_state.cursor != '\n') {
        g_state.cursor++;
    }

    int len = g_state.cursor - start;
    char *digits = malloc(len + 1);
    memcpy(digits, start, len);
    digits[len] = '\0';

    /* Skip closing quote */
    if (*g_state.cursor == delim) {
        g_state.cursor++;
    }

    /* Store as string with base indicator */
    char *text = malloc(len + 3);
    text[0] = base;
    text[1] = '\'';
    memcpy(text + 2, digits, len);
    text[len + 2] = '\0';
    free(digits);

    yylval.sval = text;
    return BOZ_LIT;
}

/* Scan a FORMAT specification as a blob (everything from '(' to matching ')')
 * Returns the content including parentheses as a string.
 */
static int scan_format_spec(void) {
    /* Skip whitespace before '(' */
    while (is_whitespace(*g_state.cursor)) {
        g_state.cursor++;
    }

    if (*g_state.cursor != '(') {
        return -1;  /* No format spec found */
    }

    char *start = g_state.cursor;
    int paren_depth = 0;

    /* Scan until matching ')' */
    while (*g_state.cursor && *g_state.cursor != '\0') {
        char c = *g_state.cursor;
        if (c == '(') {
            paren_depth++;
        } else if (c == ')') {
            paren_depth--;
            if (paren_depth == 0) {
                g_state.cursor++;  /* Include closing ')' */
                break;
            }
        } else if (c == '\'' || c == '"') {
            /* Skip quoted strings */
            char delim = c;
            g_state.cursor++;
            while (*g_state.cursor && *g_state.cursor != delim) {
                if (*g_state.cursor == delim && *(g_state.cursor + 1) == delim) {
                    g_state.cursor += 2;  /* Skip doubled quote */
                } else {
                    g_state.cursor++;
                }
            }
            if (*g_state.cursor == delim) {
                g_state.cursor++;  /* Skip closing quote */
            }
            continue;
        }
        g_state.cursor++;
    }

    int len = g_state.cursor - start;
    char *text = malloc(len + 1);
    memcpy(text, start, len);
    text[len] = '\0';

    yylval.sval = text;
    return FORMAT_SPEC;
}

/* Scan a dot operator: .AND., .OR., .NOT., .EQ., .NE., .LT., .LE., .GT., .GE.
 * Also handles .TRUE., .FALSE., and user-defined operators .name.
 */
static int scan_dot_operator(void) {
    g_state.cursor++;  /* Skip initial '.' */
    char *start = g_state.cursor;

    /* Scan letters */
    while (is_letter(*g_state.cursor)) {
        g_state.cursor++;
    }

    /* Must end with '.' */
    if (*g_state.cursor != '.') {
        /* Not a dot operator, backtrack */
        g_state.cursor = start - 1;
        return -1;
    }

    int len = g_state.cursor - start;
    g_state.cursor++;  /* Skip closing '.' */

    /* Normalize to uppercase for comparison */
    char *op = malloc(len + 1);
    for (int i = 0; i < len; i++) {
        op[i] = to_upper(start[i]);
    }
    op[len] = '\0';

    int token = -1;

    /* Match known operators */
    if (strcmp(op, "AND") == 0) token = OP_AND;
    else if (strcmp(op, "OR") == 0) token = OP_OR;
    else if (strcmp(op, "NOT") == 0) token = OP_NOT;
    else if (strcmp(op, "EQV") == 0) token = OP_EQV;
    else if (strcmp(op, "NEQV") == 0) token = OP_NEQV;
    else if (strcmp(op, "EQ") == 0) token = OP_EQ;
    else if (strcmp(op, "NE") == 0) token = OP_NE;
    else if (strcmp(op, "LT") == 0) token = OP_LT;
    else if (strcmp(op, "LE") == 0) token = OP_LE;
    else if (strcmp(op, "GT") == 0) token = OP_GT;
    else if (strcmp(op, "GE") == 0) token = OP_GE;
    else if (strcmp(op, "TRUE") == 0) token = OP_TRUE;
    else if (strcmp(op, "FALSE") == 0) token = OP_FALSE;
    else {
        /* User-defined operator */
        yylval.sval = op;
        return DEFINED_OP;
    }

    free(op);
    return token;
}

/* ========== Debug ========== */
#ifdef DEBUG_TOKENS
static const char *token_name(int tok) {
    switch (tok) {
    case 0: return "EOF";
    case NAME: return "NAME";
    case INT_LIT: return "INT_LIT";
    case REAL_LIT: return "REAL_LIT";
    case CHAR_LIT: return "CHAR_LIT";
    case BOZ_LIT: return "BOZ_LIT";
    case EOS: return "EOS";
    case COLONCOLON: return "COLONCOLON";
    case ARROW: return "ARROW";
    case STARSTAR: return "STARSTAR";
    case SLASHSLASH: return "SLASHSLASH";
    case LPAREN_SLASH: return "LPAREN_SLASH";
    case SLASH_RPAREN: return "SLASH_RPAREN";
    case EQEQ: return "EQEQ";
    case SLASHEQ: return "SLASHEQ";
    case LTEQ: return "LTEQ";
    case GTEQ: return "GTEQ";
    case OP_AND: return ".AND.";
    case OP_OR: return ".OR.";
    case OP_NOT: return ".NOT.";
    case OP_EQV: return ".EQV.";
    case OP_NEQV: return ".NEQV.";
    case OP_EQ: return ".EQ.";
    case OP_NE: return ".NE.";
    case OP_LT: return ".LT.";
    case OP_LE: return ".LE.";
    case OP_GT: return ".GT.";
    case OP_GE: return ".GE.";
    case OP_TRUE: return ".TRUE.";
    case OP_FALSE: return ".FALSE.";
    case DEFINED_OP: return "DEFINED_OP";
    default:
        if (tok < 256) {
            static char buf[8];
            sprintf(buf, "'%c'", tok);
            return buf;
        }
        {
            static char buf[16];
            sprintf(buf, "TOK_%d", tok);
            return buf;
        }
    }
}
#endif

/* ========== Main yylex ========== */

static int yylex_internal(void);

int yylex(void) {
    int tok = yylex_internal();
#ifdef DEBUG_TOKENS
    fprintf(stderr, "Token: %s", token_name(tok));
    if (tok == NAME) {
        fprintf(stderr, " str='%s' kw=%d", yylval.name.str, yylval.name.kw);
    } else if (tok == INT_LIT) {
        fprintf(stderr, " val=%lld", yylval.ival);
    } else if (tok == REAL_LIT) {
        fprintf(stderr, " val=%g", yylval.dval);
    } else if (tok == CHAR_LIT || tok == BOZ_LIT || tok == DEFINED_OP) {
        fprintf(stderr, " str='%s'", yylval.sval);
    }
    fprintf(stderr, " (line %d)\n", lex_lineno);
#endif
    return tok;
}

static int yylex_internal(void) {
    /* Check for pending token first */
    if (pending_token != 0) {
        int tok = pending_token;
        pending_token = 0;
        if (pending_sval) {
            yylval.sval = pending_sval;
            pending_sval = NULL;
        }
        return tok;
    }

    if (g_state.eof_reached) {
        return 0;
    }

    /* Get new statement if needed (BEFORE checking for EOS) */
    if (g_state.need_new_statement || !g_state.cursor) {
        g_state.need_new_statement = false;
        bool ok;
        if (g_state.source_form == SOURCE_FORM_FIXED) {
            ok = read_fixed_form_statement();
        } else {
            ok = read_free_form_statement();
        }

        if (!ok) {
            return 0;
        }
        lex_lineno = g_state.statement_start_line;

        /* Return label as INT_LIT if present (fixed-form columns 1-5) */
        if (g_state.have_label) {
            yylval.ival = g_state.statement_label;
            g_state.have_label = false;  /* Clear so we don't return it again */
            return INT_LIT;
        }
    }

    /* Skip whitespace */
    while (is_whitespace(*g_state.cursor)) {
        g_state.cursor++;
    }

    if (*g_state.cursor == '\0') {
        g_state.need_new_statement = true;
        return EOS;
    }

    char c = *g_state.cursor;

    /* Multi-character operators */
    if (c == '*' && *(g_state.cursor + 1) == '*') {
        g_state.cursor += 2;
        return STARSTAR;
    }
    if (c == '/' && *(g_state.cursor + 1) == '/') {
        g_state.cursor += 2;
        return SLASHSLASH;
    }
    if (c == ':' && *(g_state.cursor + 1) == ':') {
        g_state.cursor += 2;
        return COLONCOLON;
    }
    if (c == '=' && *(g_state.cursor + 1) == '>') {
        g_state.cursor += 2;
        return ARROW;
    }
    if (c == '=' && *(g_state.cursor + 1) == '=') {
        g_state.cursor += 2;
        return EQEQ;
    }
    if (c == '/' && *(g_state.cursor + 1) == '=') {
        g_state.cursor += 2;
        return SLASHEQ;
    }
    if (c == '<' && *(g_state.cursor + 1) == '=') {
        g_state.cursor += 2;
        return LTEQ;
    }
    if (c == '>' && *(g_state.cursor + 1) == '=') {
        g_state.cursor += 2;
        return GTEQ;
    }
    if (c == '(' && *(g_state.cursor + 1) == '/') {
        g_state.cursor += 2;
        return LPAREN_SLASH;
    }
    if (c == '/' && *(g_state.cursor + 1) == ')') {
        g_state.cursor += 2;
        return SLASH_RPAREN;
    }

    /* Dot operators (.AND., .OR., etc.) or leading-dot real (.5) */
    if (c == '.') {
        char next = *(g_state.cursor + 1);
        if (is_letter(next)) {
            int tok = scan_dot_operator();
            if (tok != -1) return tok;
        } else if (is_digit(next)) {
            /* Leading dot real literal like .5 */
            return scan_number();
        }
        /* Plain dot */
        g_state.cursor++;
        return c;
    }

    /* Character literals */
    if (c == '\'' || c == '"') {
        return scan_string(c);
    }

    /* Identifier (or keyword) - also check for BOZ literals */
    if (is_letter(c)) {
        char up = to_upper(c);
        char next = *(g_state.cursor + 1);
        /* Check for BOZ literal: B'...', O'...', Z'...' */
        if ((up == 'B' || up == 'O' || up == 'Z') && (next == '\'' || next == '"')) {
            int tok = scan_boz(up);
            if (tok != -1) return tok;
        }
        return scan_identifier();
    }

    /* Number (integer or real literal) */
    if (is_digit(c)) {
        return scan_number();
    }

    /* Single-character tokens */
    g_state.cursor++;
    return c;
}

/* ========== Initialization ========== */

int tokenizer_init(const char *filename) {
    memset(&g_state, 0, sizeof(g_state));

    g_state.input = fopen(filename, "r");
    if (!g_state.input) {
        fprintf(stderr, "Cannot open file: %s\n", filename);
        return -1;
    }

    g_state.filename = filename;
    g_state.source_form = detect_source_form(filename);
    g_state.line_buffer_size = BUFFER_SIZE;
    g_state.line_buffer = malloc(g_state.line_buffer_size);
    g_state.current_lineno = 0;
    g_state.need_new_statement = true;
    lex_lineno = 1;

    return 0;
}

int tokenizer_init_stdin(void) {
    memset(&g_state, 0, sizeof(g_state));

    g_state.input = stdin;
    g_state.filename = "<stdin>";
    g_state.source_form = SOURCE_FORM_FREE;  /* Default to free-form for stdin */
    g_state.line_buffer_size = BUFFER_SIZE;
    g_state.line_buffer = malloc(g_state.line_buffer_size);
    g_state.current_lineno = 0;
    g_state.need_new_statement = true;
    lex_lineno = 1;

    return 0;
}

void tokenizer_cleanup(void) {
    if (g_state.input && g_state.input != stdin) {
        fclose(g_state.input);
    }
    if (g_state.line_buffer) {
        free(g_state.line_buffer);
    }
    memset(&g_state, 0, sizeof(g_state));
}

/* ========== Error Reporting ========== */

void yyerror(const char *s) {
    fprintf(stderr, "Parse error at line %d: %s\n", lex_lineno, s);
}

/* ========== Main ========== */

int main(int argc, char **argv) {
    int result;
    bool print_ast = (getenv("PRINT_AST") != NULL);
    const char *filename = NULL;

    /* Parse arguments */
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "-ast") == 0) {
            print_ast = true;
        } else if (strcmp(argv[i], "-") == 0) {
            filename = NULL;  /* stdin */
        } else {
            filename = argv[i];
        }
    }

    if (filename) {
        if (tokenizer_init(filename) < 0) {
            return 1;
        }
    } else {
        tokenizer_init_stdin();
    }

    result = yyparse();

    if (result == 0 && parsed_ast != NULL && print_ast) {
        ast_print(parsed_ast, 0);
    }

    tokenizer_cleanup();
    return result;
}
