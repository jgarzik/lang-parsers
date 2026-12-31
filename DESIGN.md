# Architecture and design

`lang-parsers` demonstrates how five historically distinct language families
— each famous for breaking naive context-free LALR(1) parsing — can be parsed
cleanly using portable POSIX `lex`/`yacc` (or a hand-written tokenizer for
Fortran) with **zero shift/reduce** and **zero reduce/reduce** conflicts.

## Common pipeline

Every parser is self-contained inside its own directory and follows the same
four-stage pipeline:

```text
  source (file or stdin)
         │
         v
  lexer / tokenizer  ──>  optional disambiguation layer  ──>  LALR(1) parser
  ({lang}.l or            (symtab, <BOL> queue,               ({lang}.y)
   tokenizer.c)            ASI/goal shim, lookahead)                 │
                                                                     v
                                                            tagged-union AST
                                                            (ast.h / ast.c)
                                                              │     │     │
                                                            quiet --ast --dot
```

### Design invariants

- **Zero cross-directory dependencies**: No shared C library links the five
  parsers together. Copying any single language folder gives a complete,
  compilable project.
- **Portable POSIX.1-2017 `lex`/`yacc`**: Grammars avoid Bison-only directives
  (`%empty`, `%precedence`, `%glr-parser`, `%destructor`) and lexers avoid
  Flex-only features (`%option`, `<<EOF>>`, `yy_scan_string`). EOF errors are
  caught portably in `yywrap()` or the hand-written tokenizer.
- **Zero conflicts**: Every grammar compiles under `bison -y` and `byacc` with
  0 shift/reduce and 0 reduce/reduce conflicts and 0 useless rules.
- **Strict lexical rejection**: Unexpected characters, malformed numbers, and
  unterminated strings or comments produce explicit diagnostics and non-zero
  exit status rather than silent recovery.
- **Leak-free memory lifecycle**: Each parser frees all AST nodes, lists, and
  token strings before exit (including after syntax errors), verified under
  AddressSanitizer, UndefinedBehaviorSanitizer, and LeakSanitizer.

## Five LALR(1) disambiguation techniques

Each language illustrates a canonical compiler-design technique for bridging
context-sensitive or non-LALR(1) syntax into an LALR(1) grammar:

### 1. C99: Lexer feedback via scoped symbol table

In C, `(T) * x` is a pointer cast when `T` is a `typedef` name and a
multiplication when `T` is a variable. `c/c99.y` maintains a scoped symbol
table (`symtab_push_scope` / `symtab_pop_scope`) populated during declaration
parsing; `c/c.l` queries the table to classify identifiers as `TYPEDEF_NAME`
or `IDENTIFIER`. Splitting `paren_declarator` from `declarator` resolves the
C99 §6.7.5.3p11 parameter-list ambiguity without conflicts.

### 2. Python 3.12: `<BOL>` indentation queue, soft keywords, and PEP 701

Python's off-side rule converts leading whitespace into synthetic `INDENT`
and `DEDENT` tokens while suppressing newlines and indentation inside `()`,
`[]`, and `{}`. `python/python.l` uses a portable `<BOL>` start condition,
a unified PEP 701 f-string stack (`FSTRING_START`/`MIDDLE`/`END`), and a
two-layer `yylex()` token queue wrapping `yylex_raw()`. Layer 1 synthesizes
`INDENT`/`DEDENT`/`NEWLINE`/`ENDMARKER` without `input()`, `unput()`, or
`<<EOF>>`; Layer 2 classifies soft keywords (`match`, `case`, `type`) via
logical-line lookahead and match-block indent tracking so `python312.y`
stays pure LALR(1) with zero conflicts.

### 3. JavaScript ES5.1: Delimiter-stack ASI and RegExp/Div shim

ECMAScript has two lexical goals (`InputElementDiv` vs. `InputElementRegExp`),
Automatic Semicolon Insertion (ASI), and restricted `[no LineTerminator here]`
productions (`return`, `throw`, `break`, `continue`, postfix `++`/`--`).
`javascript/js_shim.c` wraps `js.l` (`yylex_raw`) with a delimiter stack to
switch `/` between division and regex literals (including after `if (...)`,
`while (...)`, `for (...)`, and `with (...)`) and injects synthetic `;` tokens
for ASI. In `es51.y`, `expr_no_bf` excludes `{` and `function` from expression
statements, and `expr_no_in` prevents `in` collisions in `for-in` headers.

### 4. Fortran 90: Sale statement-head classifier and unified designator

Fortran has no reserved keywords (`IF = 1`, `DO 10 I = 1, 5` vs.
`DO 10 I = 1.5`), supports both free-form (`.f90`) and fixed-form (`.f`, where
spaces are insignificant and columns 1-6 carry labels/continuations), and uses
`name(...)` identically for array subscripts and function calls.
`fortran/tokenizer.c` implements a Sale-inspired statement-head classifier on
logical lines after joining continuations, while `fortran/fortran90.y` unifies
array/call designators and left-factors parenthesized primaries.

### 5. SQL:1999: 1-token lookahead wrapper and layered predicates

SQL is almost LALR(1) except for three two-keyword phrases that collide with
enclosing clauses at 1-token lookahead (`WITH ORDINALITY` vs. `CREATE VIEW ...
WITH CHECK OPTION`, `WITH TIME ZONE` vs. `RETURNS TIMESTAMP WITH cte ...`, and
`NOT DEFERRABLE` vs. `NOT NULL` column constraints). Following PostgreSQL's
`base_yylex` pattern, `sql/sql.l` peeks one token ahead on `KW_WITH` and
`KW_NOT` to emit merged tokens across arbitrary whitespace and comments.
`sql/sql99.y` stratifies expressions into `scalar_expr`, `bool_pri`,
`predicate`, `bit_expr`, `at_expr`, `postfix_expr`, and `simple_expr`, and
separates `paren_query` from bare `query_body` to resolve `((SELECT 1))`
unambiguously.

## Trade-offs

- **Tagged-union ASTs**: Every language defines a single `AstNode` struct with
  a discriminated `AstKind` enum and union payload, optimizing readability and
  C99 portability over tight memory packing.
- **Arena allocation vs. recursive free**: Parsers with large ASTs or complex
  error unwinding (`fortran/`, `sql/`, `c/`, `python/`, `javascript/`) free
  every allocation cleanly so sanitizer leak detection runs with
  `detect_leaks=1` across both valid and intentionally invalid inputs.
- **Native compiler oracles**: Because `lex`/`yacc` grammars can accidentally
  accept invalid syntax or diverge from real compilers, `make syntax` cross-
  checks positive tests and examples against `gcc -std=c99`, `gfortran`,
  `node --check`, and Python's `ast.parse()`.
