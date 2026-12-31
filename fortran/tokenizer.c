/*
 * tokenizer.c - Fortran 90 hand-written tokenizer (ISO/IEC 1539:1991)
 *
 * Implements:
 *   - Free-form (.f90) '&' continuation preserving split strings/tokens
 *   - Fixed-form (.f) column-6 continuation via 1-line lookahead buffer,
 *     columns 1-5 numeric labels, column 1 comments (C/c/star/!), col 7-72 code
 *   - Semicolon (;) multi-statement separator (ISO F90 3.3.1.2 / 3.3.2.2)
 *   - Sale-style statement-head classification (A. H. J. Sale, Computer
 *     Journal 1971) so unreserved keywords used as assignment targets
 *     (e.g. `DO = 1`, `REAL(1) = 5.0`, `FORMAT(1) = 2`) tokenize as NAME
 *   - Exact D-exponent conversion, 1.EQ.2 lookahead, prefix char kinds,
 *     logical literal kind suffixes, and arena-tracked token strings (0 leaks)
 *   - Uniform CLI: [--ast | --dot | --tokens | --fixed | --free | --help] [file]
 */

#include <ctype.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ast.h"
#include "tokenizer.h"
#include "y.tab.h"

extern YYSTYPE yylval;
extern int yyparse(void);
extern AstNode *parsed_ast;
extern int parse_errors;

int lex_lineno = 1;
const char *lex_filename = "<stdin>";
int lex_errors = 0;

/* ========== Tokenizer Internal State ========== */

#define INIT_BUF_SIZE 4096
#define MAX_PHYS_LINE 4096
#define MAX_IDENT_LEN 256

typedef struct {
    FILE *input;
    const char *filename;
    SourceForm source_form;

    char *line_buffer;
    int line_buffer_size;
    int line_buffer_len;
    char *cursor;

    int current_lineno;
    int statement_start_line;
    bool at_statement_start;
    bool eof_reached;
    bool need_new_statement;

    int statement_label;
    bool have_label;

    /* 1-line pushback buffer for fixed-form column-6 lookahead */
    bool has_pushed_line;
    char pushed_line[MAX_PHYS_LINE];
    int pushed_lineno;

    /* Pending second token (e.g. FORMAT_SPEC or split joined keyword) */
    int pending_tok;
    YYSTYPE pending_lval;
} TokenizerState;

static TokenizerState g_state;

/* Arena for raw token strings so parse-error paths never leak memory. */
static char **arena_ptrs = NULL;
static int arena_count = 0;
static int arena_cap = 0;

static char *arena_alloc_buf(size_t len) {
    char *s = (char *)calloc(1, len + 1);
    if (!s) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    if (arena_count >= arena_cap) {
        arena_cap = arena_cap ? arena_cap * 2 : 64;
        char **np = (char **)realloc(
            arena_ptrs, (size_t)arena_cap * sizeof(char *));
        if (!np) {
            fprintf(stderr, "Out of memory\n");
            exit(1);
        }
        arena_ptrs = np;
    }
    arena_ptrs[arena_count++] = s;
    return s;
}

static char *arena_alloc_str(const char *src, size_t len) {
    char *s = arena_alloc_buf(len);
    memcpy(s, src, len);
    s[len] = '\0';
    return s;
}

static void arena_free_all(void) {
    for (int i = 0; i < arena_count; i++)
        free(arena_ptrs[i]);
    free(arena_ptrs);
    arena_ptrs = NULL;
    arena_count = 0;
    arena_cap = 0;
}

static void tok_error(const char *msg) {
    lex_errors++;
    fprintf(stderr, "%s:%d: error: %s\n",
            lex_filename ? lex_filename : "<stdin>", lex_lineno, msg);
}

/* ========== Character Helpers ========== */

static bool is_letter(char c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
}

static bool is_digit(char c) {
    return c >= '0' && c <= '9';
}

static bool is_ident_char(char c) {
    return is_letter(c) || is_digit(c) || c == '_';
}

static bool is_ws(char c) {
    return c == ' ' || c == '\t';
}

static char to_upper(char c) {
    return (c >= 'a' && c <= 'z') ? (char)(c - 'a' + 'A') : c;
}

static void ensure_line_cap(int needed) {
    if (g_state.line_buffer_len + needed + 4 < g_state.line_buffer_size)
        return;
    while (g_state.line_buffer_len + needed + 4 >= g_state.line_buffer_size)
        g_state.line_buffer_size *= 2;
    char *nb = (char *)realloc(
        g_state.line_buffer, (size_t)g_state.line_buffer_size);
    if (!nb) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    g_state.line_buffer = nb;
}

/* ========== Keyword Table (Alphabetically Sorted for Binary Search) ========== */

typedef struct {
    const char *name;
    KeywordId id;
} KeywordEntry;

static const KeywordEntry keyword_table[] = {
    {"ALLOCATABLE", KW_ALLOCATABLE},
    {"ALLOCATE",    KW_ALLOCATE},
    {"ASSIGN",      KW_ASSIGN},
    {"ASSIGNMENT",  KW_ASSIGNMENT},
    {"BACKSPACE",   KW_BACKSPACE},
    {"BLOCK",       KW_BLOCK},
    {"CALL",        KW_CALL},
    {"CASE",        KW_CASE},
    {"CHARACTER",   KW_CHARACTER},
    {"CLOSE",       KW_CLOSE},
    {"COMMON",      KW_COMMON},
    {"COMPLEX",     KW_COMPLEX},
    {"CONTAINS",    KW_CONTAINS},
    {"CONTINUE",    KW_CONTINUE},
    {"CYCLE",       KW_CYCLE},
    {"DATA",        KW_DATA},
    {"DEALLOCATE",  KW_DEALLOCATE},
    {"DEFAULT",     KW_DEFAULT},
    {"DIMENSION",   KW_DIMENSION},
    {"DO",          KW_DO},
    {"DOUBLE",      KW_DOUBLE},
    {"ELSE",        KW_ELSE},
    {"ELSEIF",      KW_ELSEIF},
    {"ELSEWHERE",   KW_ELSEWHERE},
    {"END",         KW_END},
    {"ENDDO",       KW_ENDDO},
    {"ENDFILE",     KW_ENDFILE},
    {"ENDIF",       KW_ENDIF},
    {"ENDSELECT",   KW_ENDSELECT},
    {"ENDWHERE",    KW_ENDWHERE},
    {"ENTRY",       KW_ENTRY},
    {"EQUIVALENCE", KW_EQUIVALENCE},
    {"EXIT",        KW_EXIT},
    {"EXTERNAL",    KW_EXTERNAL},
    {"FORMAT",      KW_FORMAT},
    {"FUNCTION",    KW_FUNCTION},
    {"GO",          KW_GO},
    {"GOTO",        KW_GOTO},
    {"IF",          KW_IF},
    {"IMPLICIT",    KW_IMPLICIT},
    {"IN",          KW_IN},
    {"INCLUDE",     KW_INCLUDE},
    {"INOUT",       KW_INOUT},
    {"INQUIRE",     KW_INQUIRE},
    {"INTEGER",     KW_INTEGER},
    {"INTENT",      KW_INTENT},
    {"INTERFACE",   KW_INTERFACE},
    {"INTRINSIC",   KW_INTRINSIC},
    {"KIND",        KW_KIND},
    {"LEN",         KW_LEN},
    {"LOGICAL",     KW_LOGICAL},
    {"MODULE",      KW_MODULE},
    {"NAMELIST",    KW_NAMELIST},
    {"NONE",        KW_NONE_KW},
    {"NULLIFY",     KW_NULLIFY},
    {"ONLY",        KW_ONLY},
    {"OPEN",        KW_OPEN},
    {"OPERATOR",    KW_OPERATOR},
    {"OPTIONAL",    KW_OPTIONAL},
    {"OUT",         KW_OUT},
    {"PARAMETER",   KW_PARAMETER},
    {"PAUSE",       KW_PAUSE},
    {"POINTER",     KW_POINTER},
    {"PRECISION",   KW_PRECISION},
    {"PRINT",       KW_PRINT},
    {"PRIVATE",     KW_PRIVATE},
    {"PROCEDURE",   KW_PROCEDURE},
    {"PROGRAM",     KW_PROGRAM},
    {"PUBLIC",      KW_PUBLIC},
    {"READ",        KW_READ},
    {"REAL",        KW_REAL},
    {"RECURSIVE",   KW_RECURSIVE},
    {"RESULT",      KW_RESULT},
    {"RETURN",      KW_RETURN},
    {"REWIND",      KW_REWIND},
    {"SAVE",        KW_SAVE},
    {"SELECT",      KW_SELECT},
    {"SEQUENCE",    KW_SEQUENCE},
    {"STAT",        KW_STAT},
    {"STOP",        KW_STOP},
    {"SUBROUTINE",  KW_SUBROUTINE},
    {"TARGET",      KW_TARGET},
    {"THEN",        KW_THEN},
    {"TO",          KW_TO},
    {"TYPE",        KW_TYPE},
    {"USE",         KW_USE},
    {"WHERE",       KW_WHERE},
    {"WHILE",       KW_WHILE},
    {"WRITE",       KW_WRITE},
};

static const int keyword_count =
    (int)(sizeof(keyword_table) / sizeof(keyword_table[0]));

KeywordId keyword_lookup(const char *normalized) {
    int low = 0;
    int high = keyword_count - 1;
    while (low <= high) {
        int mid = (low + high) / 2;
        int cmp = strcmp(normalized, keyword_table[mid].name);
        if (cmp == 0)
            return keyword_table[mid].id;
        if (cmp < 0)
            high = mid - 1;
        else
            low = mid + 1;
    }
    return KW_NONE;
}

/* ========== Source Form Detection ========== */

static SourceForm detect_source_form(const char *filename) {
    if (!filename)
        return SOURCE_FORM_FREE;
    const char *ext = strrchr(filename, '.');
    if (!ext)
        return SOURCE_FORM_FREE;

    char low[8];
    int i;
    for (i = 0; ext[i] && i < 7; i++)
        low[i] = (char)tolower((unsigned char)ext[i]);
    low[i] = '\0';

    if (strcmp(low, ".f") == 0 || strcmp(low, ".for") == 0 ||
        strcmp(low, ".ftn") == 0 || strcmp(low, ".fpp") == 0) {
        return SOURCE_FORM_FIXED;
    }
    return SOURCE_FORM_FREE;
}

/* ========== Physical Line Reading ========== */

static int read_physical_line(char *buf, int bufsize, int *out_lineno) {
    if (g_state.has_pushed_line) {
        g_state.has_pushed_line = false;
        size_t n = strlen(g_state.pushed_line);
        if (n >= (size_t)bufsize)
            n = (size_t)bufsize - 1;
        memcpy(buf, g_state.pushed_line, n);
        buf[n] = '\0';
        *out_lineno = g_state.pushed_lineno;
        return (int)n;
    }

    int len = 0;
    int c;
    while ((c = fgetc(g_state.input)) != EOF) {
        if (c == '\n')
            break;
        if (c == '\r') {
            int next = fgetc(g_state.input);
            if (next != '\n' && next != EOF)
                ungetc(next, g_state.input);
            break;
        }
        if (len < bufsize - 1)
            buf[len++] = (char)c;
    }
    if (c == EOF && len == 0)
        return -1;
    buf[len] = '\0';
    g_state.current_lineno++;
    *out_lineno = g_state.current_lineno;
    return len;
}

static void push_physical_line(const char *buf, int lineno) {
    g_state.has_pushed_line = true;
    g_state.pushed_lineno = lineno;
    strncpy(g_state.pushed_line, buf, sizeof(g_state.pushed_line) - 1);
    g_state.pushed_line[sizeof(g_state.pushed_line) - 1] = '\0';
}

/* ========== Free-Form Statement Reader (ISO F90 3.3.1) ========== */

static bool read_free_form_statement(void) {
    char phys[MAX_PHYS_LINE];
    bool first_line = true;
    bool continuing = false;
    bool in_string = false;
    char string_delim = 0;

    g_state.line_buffer_len = 0;
    g_state.have_label = false;
    g_state.statement_label = 0;

    while (1) {
        int lineno = 0;
        int len = read_physical_line(phys, (int)sizeof(phys), &lineno);
        if (len < 0) {
            if (g_state.line_buffer_len == 0) {
                g_state.eof_reached = true;
                return false;
            }
            break;
        }

        char *start = phys;
        while (*start == ' ' || *start == '\t')
            start++;

        /* Blank or full-line comment */
        if (!in_string && (*start == '\0' || *start == '!'))
            continue;

        bool had_leading_amp = false;
        if (!first_line && continuing && *start == '&') {
            start++;
            had_leading_amp = true;
        }

        if (first_line)
            g_state.statement_start_line = lineno;

        /* Scan content, tracking string state across continuations */
        char *end = start;
        for (char *p = start; *p; p++) {
            if (in_string) {
                if (*p == string_delim) {
                    if (*(p + 1) == string_delim)
                        p++;
                    else
                        in_string = false;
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

        continuing = false;
        if (end > start) {
            char *amp = end - 1;
            while (amp >= start && (*amp == ' ' || *amp == '\t'))
                amp--;
            if (amp >= start && *amp == '&') {
                continuing = true;
                end = amp;
            }
        }

        int content_len = (int)(end - start);
        if (content_len > 0) {
            ensure_line_cap(content_len + 2);
            /* Preserve split tokens/strings when leading '&' is present. */
            if (!first_line && !had_leading_amp && !in_string &&
                g_state.line_buffer_len > 0) {
                g_state.line_buffer[g_state.line_buffer_len++] = ' ';
            }
            memcpy(g_state.line_buffer + g_state.line_buffer_len,
                   start, (size_t)content_len);
            g_state.line_buffer_len += content_len;
        }

        first_line = false;
        if (!continuing)
            break;
    }

    g_state.line_buffer[g_state.line_buffer_len] = '\0';
    g_state.cursor = g_state.line_buffer;
    g_state.at_statement_start = true;
    return true;
}

/* ========== Fixed-Form Statement Reader (ISO F90 3.3.2) ========== */

static bool is_fixed_comment_or_blank(const char *phys, int len) {
    if (len == 0)
        return true;
    char c1 = phys[0];
    if (c1 == 'C' || c1 == 'c' || c1 == '*' || c1 == '!')
        return true;
    int limit = len < 72 ? len : 72;
    for (int i = 0; i < limit; i++) {
        if (phys[i] != ' ' && phys[i] != '\t') {
            if (phys[i] == '!')
                return true;
            return false;
        }
    }
    return true;
}

static void append_fixed_cols(const char *phys, int len,
                              bool *in_string, char *string_delim) {
    int stmt_start = (len >= 7) ? 6 : len;
    int stmt_end = (len > 72) ? 72 : len;

    for (int i = stmt_start; i < stmt_end; i++) {
        char c = phys[i];
        if (*in_string) {
            if (c == *string_delim) {
                if (i + 1 < stmt_end && phys[i + 1] == *string_delim)
                    i++;
                else
                    *in_string = false;
            }
        } else {
            if (c == '\'' || c == '"') {
                *in_string = true;
                *string_delim = c;
            } else if (c == '!') {
                stmt_end = i;
                break;
            }
        }
    }

    if (!*in_string) {
        while (stmt_end > stmt_start && phys[stmt_end - 1] == ' ')
            stmt_end--;
    }

    int content_len = stmt_end - stmt_start;
    if (content_len > 0) {
        ensure_line_cap(content_len + 2);
        memcpy(g_state.line_buffer + g_state.line_buffer_len,
               phys + stmt_start, (size_t)content_len);
        g_state.line_buffer_len += content_len;
    }
}

static bool read_fixed_form_statement(void) {
    char phys[MAX_PHYS_LINE];
    bool in_string = false;
    char string_delim = 0;

    g_state.line_buffer_len = 0;
    g_state.have_label = false;
    g_state.statement_label = 0;

    /* Find first non-blank, non-comment line */
    int lineno = 0;
    int len = 0;
    while (1) {
        len = read_physical_line(phys, (int)sizeof(phys), &lineno);
        if (len < 0) {
            g_state.eof_reached = true;
            return false;
        }
        if (!is_fixed_comment_or_blank(phys, len))
            break;
    }

    g_state.statement_start_line = lineno;

    /* Parse numeric statement label from columns 1-5 */
    int label_val = 0;
    bool has_digit = false;
    int lim = len < 5 ? len : 5;
    for (int i = 0; i < lim; i++) {
        if (is_digit(phys[i])) {
            label_val = label_val * 10 + (phys[i] - '0');
            has_digit = true;
        }
    }
    if (has_digit) {
        g_state.have_label = true;
        g_state.statement_label = label_val;
    }

    append_fixed_cols(phys, len, &in_string, &string_delim);

    /* Peek subsequent lines to join column-6 continuations */
    while (1) {
        int next_lineno = 0;
        int next_len = read_physical_line(phys, (int)sizeof(phys), &next_lineno);
        if (next_len < 0)
            break;
        if (is_fixed_comment_or_blank(phys, next_len))
            continue;
        bool is_cont = (next_len >= 6 && phys[5] != ' ' && phys[5] != '0');
        if (!is_cont) {
            push_physical_line(phys, next_lineno);
            break;
        }
        append_fixed_cols(phys, next_len, &in_string, &string_delim);
    }

    g_state.line_buffer[g_state.line_buffer_len] = '\0';
    g_state.cursor = g_state.line_buffer;
    g_state.at_statement_start = true;
    return true;
}

/* ========== Sale-Style Statement-Head Disambiguation ========== */

/*
 * Check whether the current statement beginning at `after_ident` is an
 * assignment statement (`kw = expr` or `kw(...) = expr` or `kw%comp = expr`,
 * with no top-level `::`). If so, the leading keyword is a variable name!
 */
static bool looks_like_assignment_lhs(const char *p) {
    while (is_ws(*p))
        p++;

    /* Skip optional chained `(...)` and `%member` designator suffixes */
    while (*p == '(' || *p == '%') {
        if (*p == '(') {
            int depth = 1;
            bool in_str = false;
            char delim = 0;
            p++;
            while (*p && depth > 0) {
                if (in_str) {
                    if (*p == delim) {
                        if (*(p + 1) == delim) p++;
                        else in_str = false;
                    }
                } else if (*p == '\'' || *p == '"') {
                    in_str = true;
                    delim = *p;
                } else if (*p == '(') {
                    depth++;
                } else if (*p == ')') {
                    depth--;
                }
                p++;
            }
            if (depth != 0)
                return false;
        } else {
            p++;
            while (is_ws(*p)) p++;
            while (is_ident_char(*p)) p++;
        }
        while (is_ws(*p))
            p++;
    }

    /* Assignment `=` (not `==`) or pointer assignment `=>` */
    if (*p == '=' && *(p + 1) != '=')
        return true;
    return false;
}

/* ========== Token Scanners ========== */

static int scan_format_spec(void);
static int scan_string(char delim);

static int keyword_to_token(KeywordId kid) {
    switch (kid) {
    case KW_PROGRAM:     return KW_PROGRAM_TOK;
    case KW_END:         return KW_END_TOK;
    case KW_INTEGER:     return KW_INTEGER_TOK;
    case KW_REAL:        return KW_REAL_TOK;
    case KW_DOUBLE:      return KW_DOUBLE_TOK;
    case KW_PRECISION:   return KW_PRECISION_TOK;
    case KW_COMPLEX:     return KW_COMPLEX_TOK;
    case KW_CHARACTER:   return KW_CHARACTER_TOK;
    case KW_LOGICAL:     return KW_LOGICAL_TOK;
    case KW_IMPLICIT:    return KW_IMPLICIT_TOK;
    case KW_NONE_KW:     return KW_NONE_TOK;
    case KW_IF:          return KW_IF_TOK;
    case KW_THEN:        return KW_THEN_TOK;
    case KW_ELSE:        return KW_ELSE_TOK;
    case KW_ELSEIF:      return KW_ELSEIF_TOK;
    case KW_ENDIF:       return KW_ENDIF_TOK;
    case KW_DO:          return KW_DO_TOK;
    case KW_WHILE:       return KW_WHILE_TOK;
    case KW_ENDDO:       return KW_ENDDO_TOK;
    case KW_PRINT:       return KW_PRINT_TOK;
    case KW_CALL:        return KW_CALL_TOK;
    case KW_CONTINUE:    return KW_CONTINUE_TOK;
    case KW_CYCLE:       return KW_CYCLE_TOK;
    case KW_EXIT:        return KW_EXIT_TOK;
    case KW_RETURN:      return KW_RETURN_TOK;
    case KW_STOP:        return KW_STOP_TOK;
    case KW_PARAMETER:   return KW_PARAMETER_TOK;
    case KW_ALLOCATABLE: return KW_ALLOCATABLE_TOK;
    case KW_POINTER:     return KW_POINTER_TOK;
    case KW_TARGET:      return KW_TARGET_TOK;
    case KW_SAVE:        return KW_SAVE_TOK;
    case KW_INTENT:      return KW_INTENT_TOK;
    case KW_IN:          return KW_IN_TOK;
    case KW_OUT:         return KW_OUT_TOK;
    case KW_INOUT:       return KW_INOUT_TOK;
    case KW_OPTIONAL:    return KW_OPTIONAL_TOK;
    case KW_DIMENSION:   return KW_DIMENSION_TOK;
    case KW_KIND:        return KW_KIND_TOK;
    case KW_LEN:         return KW_LEN_TOK;
    case KW_SUBROUTINE:  return KW_SUBROUTINE_TOK;
    case KW_FUNCTION:    return KW_FUNCTION_TOK;
    case KW_CONTAINS:    return KW_CONTAINS_TOK;
    case KW_RESULT:      return KW_RESULT_TOK;
    case KW_RECURSIVE:   return KW_RECURSIVE_TOK;
    case KW_READ:        return KW_READ_TOK;
    case KW_WRITE:       return KW_WRITE_TOK;
    case KW_OPEN:        return KW_OPEN_TOK;
    case KW_CLOSE:       return KW_CLOSE_TOK;
    case KW_INQUIRE:     return KW_INQUIRE_TOK;
    case KW_BACKSPACE:   return KW_BACKSPACE_TOK;
    case KW_REWIND:      return KW_REWIND_TOK;
    case KW_ENDFILE:     return KW_ENDFILE_TOK;
    case KW_FORMAT:      return KW_FORMAT_TOK;
    case KW_MODULE:      return KW_MODULE_TOK;
    case KW_USE:         return KW_USE_TOK;
    case KW_ONLY:        return KW_ONLY_TOK;
    case KW_INTERFACE:   return KW_INTERFACE_TOK;
    case KW_PROCEDURE:   return KW_PROCEDURE_TOK;
    case KW_SELECT:      return KW_SELECT_TOK;
    case KW_CASE:        return KW_CASE_TOK;
    case KW_DEFAULT:     return KW_DEFAULT_TOK;
    case KW_ENDSELECT:   return KW_ENDSELECT_TOK;
    case KW_WHERE:       return KW_WHERE_TOK;
    case KW_ELSEWHERE:   return KW_ELSEWHERE_TOK;
    case KW_ENDWHERE:    return KW_ENDWHERE_TOK;
    case KW_GOTO:        return KW_GOTO_TOK;
    case KW_GO:          return KW_GO_TOK;
    case KW_TO:          return KW_TO_TOK;
    case KW_PAUSE:       return KW_PAUSE_TOK;
    case KW_TYPE:        return KW_TYPE_TOK;
    case KW_SEQUENCE:    return KW_SEQUENCE_TOK;
    case KW_DATA:        return KW_DATA_TOK;
    case KW_COMMON:      return KW_COMMON_TOK;
    case KW_EQUIVALENCE: return KW_EQUIVALENCE_TOK;
    case KW_NAMELIST:    return KW_NAMELIST_TOK;
    case KW_EXTERNAL:    return KW_EXTERNAL_TOK;
    case KW_INTRINSIC:   return KW_INTRINSIC_TOK;
    case KW_PUBLIC:      return KW_PUBLIC_TOK;
    case KW_PRIVATE:     return KW_PRIVATE_TOK;
    case KW_ALLOCATE:    return KW_ALLOCATE_TOK;
    case KW_DEALLOCATE:  return KW_DEALLOCATE_TOK;
    case KW_NULLIFY:     return KW_NULLIFY_TOK;
    case KW_STAT:        return KW_STAT_TOK;
    case KW_BLOCK:       return KW_BLOCK_TOK;
    case KW_ENTRY:       return KW_ENTRY_TOK;
    case KW_OPERATOR:    return KW_OPERATOR_TOK;
    case KW_ASSIGNMENT:  return KW_ASSIGNMENT_TOK;
    case KW_ASSIGN:      return KW_ASSIGN_TOK;
    case KW_INCLUDE:     return KW_INCLUDE_TOK;
    default:             return NAME;
    }
}

/* Split joined F90 Table 3.1 compound keywords (e.g. ENDPROGRAM -> END PROGRAM). */
static int try_split_compound_keyword(const char *norm, bool at_start) {
    if (!at_start)
        return 0;
    static const struct {
        const char *joined;
        int first_tok;
        const char *first_str;
        int second_tok;
        const char *second_str;
    } pairs[] = {
        {"ENDPROGRAM",    KW_END_TOK, "END", KW_PROGRAM_TOK, "PROGRAM"},
        {"ENDSUBROUTINE", KW_END_TOK, "END", KW_SUBROUTINE_TOK, "SUBROUTINE"},
        {"ENDFUNCTION",   KW_END_TOK, "END", KW_FUNCTION_TOK, "FUNCTION"},
        {"ENDMODULE",     KW_END_TOK, "END", KW_MODULE_TOK, "MODULE"},
        {"ENDTYPE",       KW_END_TOK, "END", KW_TYPE_TOK, "TYPE"},
        {"ENDINTERFACE",  KW_END_TOK, "END", KW_INTERFACE_TOK, "INTERFACE"},
        {"ENDBLOCKDATA",  KW_END_TOK, "END", KW_BLOCK_TOK, "BLOCK"},
        {"DOUBLEPRECISION", KW_DOUBLE_TOK, "DOUBLE",
         KW_PRECISION_TOK, "PRECISION"},
        {"BLOCKDATA",     KW_BLOCK_TOK, "BLOCK", KW_DATA_TOK, "DATA"},
        {"SELECTCASE",    KW_SELECT_TOK, "SELECT", KW_CASE_TOK, "CASE"},
        {NULL, 0, NULL, 0, NULL}
    };
    for (int i = 0; pairs[i].joined; i++) {
        if (strcmp(norm, pairs[i].joined) == 0) {
            yylval.name.str = arena_alloc_str(
                pairs[i].first_str, strlen(pairs[i].first_str));
            yylval.name.kw = KW_NONE;
            g_state.pending_tok = pairs[i].second_tok;
            g_state.pending_lval.name.str = arena_alloc_str(
                pairs[i].second_str, strlen(pairs[i].second_str));
            g_state.pending_lval.name.kw = KW_NONE;
            return pairs[i].first_tok;
        }
    }
    return 0;
}

static int scan_identifier(void) {
    bool at_start = g_state.at_statement_start;
    char *start = g_state.cursor;
    while (is_ident_char(*g_state.cursor))
        g_state.cursor++;

    /* Character literal with kind prefix: `ascii_'hello'` (ISO F90 4.3.2.1) */
    if (*g_state.cursor == '\'' || *g_state.cursor == '"') {
        if (g_state.cursor > start && *(g_state.cursor - 1) == '_')
            return scan_string(*g_state.cursor);
    }

    int len = (int)(g_state.cursor - start);
    if (len > MAX_IDENT_LEN)
        len = MAX_IDENT_LEN;

    char *text = arena_alloc_str(start, (size_t)len);
    char norm[MAX_IDENT_LEN + 1];
    for (int i = 0; i < len; i++)
        norm[i] = to_upper(text[i]);
    norm[len] = '\0';

    /* If statement starts with `kw = ...` or `kw(...) = ...`, it's a variable */
    if (at_start && looks_like_assignment_lhs(g_state.cursor)) {
        yylval.name.str = text;
        yylval.name.kw = KW_NONE;
        return NAME;
    }

    int split_tok = try_split_compound_keyword(norm, at_start);
    if (split_tok != 0)
        return split_tok;

    KeywordId kid = keyword_lookup(norm);
    yylval.name.str = text;
    yylval.name.kw = kid;

    if (kid == KW_FORMAT) {
        int fmt_tok = scan_format_spec();
        if (fmt_tok == FORMAT_SPEC) {
            g_state.pending_tok = FORMAT_SPEC;
            g_state.pending_lval.sval = yylval.sval;
            /* Restore FORMAT's own yylval */
            yylval.name.str = text;
            yylval.name.kw = kid;
        } else if (fmt_tok == LEX_ERROR) {
            return LEX_ERROR;
        }
        return KW_FORMAT_TOK;
    }

    return keyword_to_token(kid);
}

static bool has_exponent_digits(const char *p) {
    if (*p == '+' || *p == '-')
        p++;
    return is_digit(*p);
}

static int scan_number(void) {
    char *start = g_state.cursor;
    bool has_dot = false;
    bool has_exp = false;

    while (is_digit(*g_state.cursor))
        g_state.cursor++;

    /* Character literal with numeric kind prefix: `1_'abc'` (ISO F90 4.3.2.1) */
    if (*g_state.cursor == '_' &&
        (*(g_state.cursor + 1) == '\'' || *(g_state.cursor + 1) == '"')) {
        g_state.cursor++;
        return scan_string(*g_state.cursor);
    }

    /* Check decimal point without stealing `.EQ.` / `.DOT.` from `1.EQ.2` */
    if (*g_state.cursor == '.') {
        char next = *(g_state.cursor + 1);
        if (is_digit(next)) {
            has_dot = true;
            g_state.cursor++;
            while (is_digit(*g_state.cursor))
                g_state.cursor++;
        } else if ((to_upper(next) == 'E' || to_upper(next) == 'D') &&
                   has_exponent_digits(g_state.cursor + 2)) {
            has_dot = true;
            g_state.cursor++;
        } else if (!is_letter(next)) {
            has_dot = true;
            g_state.cursor++;
        }
    }

    /* Exponent E or D */
    char ec = to_upper(*g_state.cursor);
    if (ec == 'E' || ec == 'D') {
        char *exp_start = g_state.cursor;
        g_state.cursor++;
        if (*g_state.cursor == '+' || *g_state.cursor == '-')
            g_state.cursor++;
        if (is_digit(*g_state.cursor)) {
            has_exp = true;
            while (is_digit(*g_state.cursor))
                g_state.cursor++;
        } else {
            g_state.cursor = exp_start;
        }
    }

    int len = (int)(g_state.cursor - start);
    char num_buf[256];
    int copy_len = len < 255 ? len : 255;
    for (int i = 0; i < copy_len; i++) {
        char c = start[i];
        num_buf[i] = (c == 'D' || c == 'd') ? 'e' : c;
    }
    num_buf[copy_len] = '\0';

    /* Optional kind parameter `_kind` */
    if (*g_state.cursor == '_') {
        g_state.cursor++;
        if (is_digit(*g_state.cursor)) {
            while (is_digit(*g_state.cursor))
                g_state.cursor++;
        } else if (is_letter(*g_state.cursor)) {
            while (is_ident_char(*g_state.cursor))
                g_state.cursor++;
        }
    }

    if (has_dot || has_exp) {
        yylval.dval = strtod(num_buf, NULL);
        return REAL_LIT;
    }
    yylval.ival = strtoll(num_buf, NULL, 10);
    return INT_LIT;
}

static int scan_string(char delim) {
    g_state.cursor++;
    char *p = g_state.cursor;
    int len = 0;
    bool closed = false;

    while (*p) {
        if (*p == delim) {
            if (*(p + 1) == delim) {
                p += 2;
                len++;
            } else {
                closed = true;
                break;
            }
        } else {
            p++;
            len++;
        }
    }

    if (!closed) {
        tok_error("unterminated character literal");
        g_state.cursor = p;
        return LEX_ERROR;
    }

    char *text = arena_alloc_buf((size_t)len);
    int i = 0;
    while (g_state.cursor < p) {
        if (*g_state.cursor == delim && *(g_state.cursor + 1) == delim) {
            text[i++] = delim;
            g_state.cursor += 2;
        } else {
            text[i++] = *g_state.cursor++;
        }
    }
    text[i] = '\0';
    g_state.cursor++; /* closing quote */

    yylval.sval = text;
    return CHAR_LIT;
}

static int scan_boz(char base) {
    g_state.cursor++;
    char delim = *g_state.cursor;
    if (delim != '\'' && delim != '"') {
        g_state.cursor--;
        return -1;
    }
    g_state.cursor++;
    char *start = g_state.cursor;
    while (*g_state.cursor && *g_state.cursor != delim)
        g_state.cursor++;
    if (*g_state.cursor != delim) {
        tok_error("unterminated BOZ literal");
        return LEX_ERROR;
    }

    int len = (int)(g_state.cursor - start);
    g_state.cursor++;

    char *buf = arena_alloc_buf((size_t)len + 2);
    buf[0] = base;
    buf[1] = '\'';
    memcpy(buf + 2, start, (size_t)len);
    buf[len + 2] = '\0';
    yylval.sval = buf;
    return BOZ_LIT;
}

static int scan_format_spec(void) {
    while (is_ws(*g_state.cursor))
        g_state.cursor++;
    if (*g_state.cursor != '(')
        return -1;

    char *start = g_state.cursor;
    int depth = 0;
    while (*g_state.cursor) {
        char c = *g_state.cursor;
        if (c == '(') {
            depth++;
            g_state.cursor++;
        } else if (c == ')') {
            depth--;
            g_state.cursor++;
            if (depth == 0)
                break;
        } else if (c == '\'' || c == '"') {
            char delim = c;
            g_state.cursor++;
            while (*g_state.cursor) {
                if (*g_state.cursor == delim) {
                    if (*(g_state.cursor + 1) == delim) {
                        g_state.cursor += 2;
                    } else {
                        g_state.cursor++;
                        break;
                    }
                } else {
                    g_state.cursor++;
                }
            }
        } else {
            g_state.cursor++;
        }
    }

    if (depth != 0) {
        tok_error("unterminated FORMAT specification");
        return LEX_ERROR;
    }

    int len = (int)(g_state.cursor - start);
    yylval.sval = arena_alloc_str(start, (size_t)len);
    return FORMAT_SPEC;
}

static int scan_dot_operator(void) {
    g_state.cursor++;
    char *start = g_state.cursor;
    while (is_letter(*g_state.cursor))
        g_state.cursor++;
    if (*g_state.cursor != '.') {
        g_state.cursor = start - 1;
        return -1;
    }
    int len = (int)(g_state.cursor - start);
    g_state.cursor++;

    char op[64];
    int clen = len < 63 ? len : 63;
    for (int i = 0; i < clen; i++)
        op[i] = to_upper(start[i]);
    op[clen] = '\0';

    int tok = -1;
    if (strcmp(op, "AND") == 0) tok = OP_AND;
    else if (strcmp(op, "OR") == 0) tok = OP_OR;
    else if (strcmp(op, "NOT") == 0) tok = OP_NOT;
    else if (strcmp(op, "EQV") == 0) tok = OP_EQV;
    else if (strcmp(op, "NEQV") == 0) tok = OP_NEQV;
    else if (strcmp(op, "EQ") == 0) tok = OP_EQ;
    else if (strcmp(op, "NE") == 0) tok = OP_NE;
    else if (strcmp(op, "LT") == 0) tok = OP_LT;
    else if (strcmp(op, "LE") == 0) tok = OP_LE;
    else if (strcmp(op, "GT") == 0) tok = OP_GT;
    else if (strcmp(op, "GE") == 0) tok = OP_GE;
    else if (strcmp(op, "TRUE") == 0) tok = OP_TRUE;
    else if (strcmp(op, "FALSE") == 0) tok = OP_FALSE;

    /* Optional logical literal kind suffix: `.TRUE._4` (ISO F90 4.3.3) */
    if ((tok == OP_TRUE || tok == OP_FALSE) && *g_state.cursor == '_') {
        g_state.cursor++;
        while (is_ident_char(*g_state.cursor))
            g_state.cursor++;
    }

    if (tok != -1)
        return tok;

    yylval.sval = arena_alloc_str(start - 1, (size_t)len + 2);
    return DEFINED_OP;
}

/* ========== Main yylex() ========== */

int yylex(void) {
    if (g_state.pending_tok != 0) {
        int tok = g_state.pending_tok;
        g_state.pending_tok = 0;
        yylval = g_state.pending_lval;
        g_state.at_statement_start = false;
        return tok;
    }

    if (g_state.eof_reached)
        return 0;

    if (g_state.need_new_statement || !g_state.cursor) {
        g_state.need_new_statement = false;
        bool ok = (g_state.source_form == SOURCE_FORM_FIXED) ?
                  read_fixed_form_statement() : read_free_form_statement();
        if (!ok)
            return 0;
        lex_lineno = g_state.statement_start_line;
        if (g_state.have_label) {
            yylval.ival = g_state.statement_label;
            g_state.have_label = false;
            /* Statement still begins with its first keyword/name after label */
            g_state.at_statement_start = true;
            return INT_LIT;
        }
    }

    while (is_ws(*g_state.cursor))
        g_state.cursor++;

    if (*g_state.cursor == '\0') {
        g_state.need_new_statement = true;
        g_state.at_statement_start = true;
        return EOS;
    }

    /* Semicolon statement separator (ISO F90 3.3.1.2 / 3.3.2.2) */
    if (*g_state.cursor == ';') {
        g_state.cursor++;
        while (is_ws(*g_state.cursor) || *g_state.cursor == ';')
            g_state.cursor++;
        if (*g_state.cursor == '\0')
            g_state.need_new_statement = true;
        g_state.at_statement_start = true;
        return EOS;
    }

    char c = *g_state.cursor;
    char next = *(g_state.cursor + 1);

    /* Multi-character operators */
    if (c == '*' && next == '*') { g_state.cursor += 2; g_state.at_statement_start = false; return STARSTAR; }
    if (c == '/' && next == '/') { g_state.cursor += 2; g_state.at_statement_start = false; return SLASHSLASH; }
    if (c == ':' && next == ':') { g_state.cursor += 2; g_state.at_statement_start = false; return COLONCOLON; }
    if (c == '=' && next == '>') { g_state.cursor += 2; g_state.at_statement_start = false; return ARROW; }
    if (c == '=' && next == '=') { g_state.cursor += 2; g_state.at_statement_start = false; return EQEQ; }
    if (c == '/' && next == '=') { g_state.cursor += 2; g_state.at_statement_start = false; return SLASHEQ; }
    if (c == '<' && next == '=') { g_state.cursor += 2; g_state.at_statement_start = false; return LTEQ; }
    if (c == '>' && next == '=') { g_state.cursor += 2; g_state.at_statement_start = false; return GTEQ; }
    if (c == '(' && next == '/') { g_state.cursor += 2; g_state.at_statement_start = false; return LPAREN_SLASH; }
    if (c == '/' && next == ')') { g_state.cursor += 2; g_state.at_statement_start = false; return SLASH_RPAREN; }

    if (c == '.') {
        if (is_letter(next)) {
            int tok = scan_dot_operator();
            if (tok != -1) {
                g_state.at_statement_start = false;
                return tok;
            }
        } else if (is_digit(next)) {
            g_state.at_statement_start = false;
            return scan_number();
        }
        g_state.cursor++;
        g_state.at_statement_start = false;
        return '.';
    }

    if (c == '\'' || c == '"') {
        g_state.at_statement_start = false;
        return scan_string(c);
    }

    if (is_letter(c)) {
        char up = to_upper(c);
        if ((up == 'B' || up == 'O' || up == 'Z') &&
            (next == '\'' || next == '"')) {
            int tok = scan_boz(up);
            if (tok != -1) {
                g_state.at_statement_start = false;
                return tok;
            }
        }
        int tok = scan_identifier();
        g_state.at_statement_start = false;
        return tok;
    }

    if (is_digit(c)) {
        int tok = scan_number();
        /* Keep at_statement_start true after a free-form numeric label! */
        if (g_state.at_statement_start && tok == INT_LIT)
            g_state.at_statement_start = true;
        else
            g_state.at_statement_start = false;
        return tok;
    }

    if (strchr("()+-*/=,:<>%", c) != NULL) {
        g_state.cursor++;
        g_state.at_statement_start = false;
        return (unsigned char)c;
    }

    tok_error("unexpected character");
    g_state.cursor++;
    g_state.at_statement_start = false;
    return LEX_ERROR;
}

/* ========== Lifecycle & CLI ========== */

int tokenizer_init(const char *filename, SourceForm forced_form) {
    memset(&g_state, 0, sizeof(g_state));
    g_state.input = fopen(filename, "r");
    if (!g_state.input) {
        perror(filename);
        return -1;
    }
    g_state.filename = filename;
    lex_filename = filename;
    g_state.source_form = (forced_form != SOURCE_FORM_UNKNOWN) ?
                          forced_form : detect_source_form(filename);
    g_state.line_buffer_size = INIT_BUF_SIZE;
    g_state.line_buffer = (char *)malloc((size_t)g_state.line_buffer_size);
    if (!g_state.line_buffer) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    g_state.need_new_statement = true;
    lex_lineno = 1;
    return 0;
}

int tokenizer_init_stdin(SourceForm forced_form) {
    memset(&g_state, 0, sizeof(g_state));
    g_state.input = stdin;
    g_state.filename = "<stdin>";
    lex_filename = "<stdin>";
    g_state.source_form = (forced_form != SOURCE_FORM_UNKNOWN) ?
                          forced_form : SOURCE_FORM_FREE;
    g_state.line_buffer_size = INIT_BUF_SIZE;
    g_state.line_buffer = (char *)malloc((size_t)g_state.line_buffer_size);
    if (!g_state.line_buffer) {
        fprintf(stderr, "Out of memory\n");
        exit(1);
    }
    g_state.need_new_statement = true;
    lex_lineno = 1;
    return 0;
}

void tokenizer_cleanup(void) {
    if (g_state.input && g_state.input != stdin)
        fclose(g_state.input);
    free(g_state.line_buffer);
    arena_free_all();
    memset(&g_state, 0, sizeof(g_state));
}

void yyerror(const char *s) {
    parse_errors++;
    fprintf(stderr, "%s:%d: error: %s\n",
            lex_filename ? lex_filename : "<stdin>", lex_lineno, s);
}

static const char *tok_label(int tok) {
    switch (tok) {
    case NAME:         return "NAME";
    case INT_LIT:      return "INT_LIT";
    case REAL_LIT:     return "REAL_LIT";
    case CHAR_LIT:     return "CHAR_LIT";
    case BOZ_LIT:      return "BOZ_LIT";
    case FORMAT_SPEC:  return "FORMAT_SPEC";
    case EOS:          return "EOS";
    case LEX_ERROR:    return "LEX_ERROR";
    default:
        if (tok >= 32 && tok < 127)
            return "PUNCT";
        return "KEYWORD/OP";
    }
}

static void print_usage(const char *prog) {
    fprintf(stderr,
            "Usage: %s [--ast | --dot | --tokens | --fixed | --free | --help]"
            " [file]\n", prog);
}

int main(int argc, char **argv) {
    bool dump_ast = getenv("PRINT_AST") != NULL;
    bool dump_dot = false;
    bool dump_tokens = false;
    SourceForm forced_form = SOURCE_FORM_UNKNOWN;
    const char *filename = NULL;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--ast") == 0 || strcmp(argv[i], "-ast") == 0) {
            dump_ast = true;
        } else if (strcmp(argv[i], "--dot") == 0) {
            dump_dot = true;
        } else if (strcmp(argv[i], "--tokens") == 0) {
            dump_tokens = true;
        } else if (strcmp(argv[i], "--fixed") == 0) {
            forced_form = SOURCE_FORM_FIXED;
        } else if (strcmp(argv[i], "--free") == 0) {
            forced_form = SOURCE_FORM_FREE;
        } else if (strcmp(argv[i], "--help") == 0 ||
                   strcmp(argv[i], "-h") == 0) {
            print_usage(argv[0]);
            return 0;
        } else if (strcmp(argv[i], "-") == 0) {
            filename = NULL;
        } else if (argv[i][0] == '-') {
            fprintf(stderr, "Unknown option: %s\n", argv[i]);
            print_usage(argv[0]);
            return 2;
        } else if (!filename) {
            filename = argv[i];
        } else {
            fprintf(stderr, "Unexpected argument: %s\n", argv[i]);
            print_usage(argv[0]);
            return 2;
        }
    }

    if (filename) {
        if (tokenizer_init(filename, forced_form) < 0)
            return 1;
    } else {
        tokenizer_init_stdin(forced_form);
    }

    if (dump_tokens) {
        int tok;
        while ((tok = yylex()) != 0)
            printf("%d\t%s\n", lex_lineno, tok_label(tok));
        tokenizer_cleanup();
        return lex_errors ? 1 : 0;
    }

    int result = yyparse();
    int failed = (result != 0 || lex_errors > 0 || parse_errors > 0);
    if (!failed && parsed_ast != NULL) {
        if (dump_ast)
            ast_print(parsed_ast, 0);
        if (dump_dot)
            ast_print_dot(parsed_ast, stdout);
    }

    ast_free(parsed_ast);
    tokenizer_cleanup();
    return failed ? 1 : 0;
}
