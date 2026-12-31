# Fortran 90 parser

Portable POSIX `yacc` grammar paired with a hand-written tokenizer
(`tokenizer.c`) for ISO/IEC 1539:1991 (Fortran 90), supporting both free-form
(`.f90`) and fixed-form (`.f`) source files.

## Build and usage

Build standalone from this directory or via the top-level `Makefile`:

```sh
# Standalone build
yacc -d fortran90.y && cc -std=c99 -D_POSIX_C_SOURCE=200809L -O2 \
  -o parser tokenizer.c y.tab.c ast.c

# Or from repository root
make fortran
```

Run the parser on a file or standard input (source form is auto-detected from
file extension and can be overridden with `--fixed` or `--free`):

```sh
./parser examples/matrix_stats.f90            # quiet validation (exit 0/1)
./parser --ast examples/numerical_ode.f90     # print ASCII AST
./parser --dot examples/matrix_stats.f90 | dot -Tsvg -o ast.svg
./parser --tokens examples/legacy_gauss.f     # dump tokens (fixed form)
./parser --fixed < examples/legacy_gauss.f    # read fixed form from stdin
```

## Grammar highlights for study

- **Why a hand-written tokenizer instead of `lex`?**: Fortran has two distinct
  physical layouts (free-form `&` continuations vs. fixed-form columns 1–5
  labels, column 6 continuation, columns 7–72 code), `;` statement separators,
  and unreserved keywords. `tokenizer.c` buffers each complete logical
  statement before tokenizing.
- **Sale-style statement-head classification**: Following A. H. J. Sale's
  classic 1971 paper (*The Classification of FORTRAN Statements*),
  `tokenizer.c` inspects buffered statements starting with a keyword: when
  followed by `=` or `(...) =` (without `::`), it emits `NAME` instead of a
  keyword token so `DO = 1`, `REAL(1) = 5.0`, and `FORMAT(1) = 2` parse
  cleanly with **0 shift/reduce and 0 reduce/reduce conflicts**.
- **Unified `designator` (ISO F90 R611 / R1210)**: Array references, slices,
  substrings, and function calls share identical `name(...)` syntax in Fortran
  and are parsed uniformly, avoiding the classic LALR(1) reduce/reduce conflict.
- **Left-factored parenthesized primaries**: `(expr)`, complex literals
  `(re, im)`, and implied-DO lists `(e1, ..., i=1,n)` share a single
  left-factored `paren_expr_list` rule with zero conflicts.
- **Fixed-form boundary**: Fixed-form tokenization supports column-6
  continuations, columns 1–5 labels, column 1 comments, and columns 7–72
  slicing; arbitrary insignificant-blank removal inside split keywords
  (e.g. `INTE GER`) is not performed outside F90 Table 3.1 compound keywords.

## Examples and tests

- `examples/matrix_stats.f90` — modules, derived types, allocatables,
  `WHERE`/`ELSEWHERE`, implied-DO array constructors.
- `examples/numerical_ode.f90` — `RECURSIVE FUNCTION`, internal `CONTAINS`,
  `INTERFACE OPERATOR(+)`, `SELECT CASE`, I/O specifiers.
- `examples/legacy_gauss.f` — fixed-form F77/F90 with column-6 continuations,
  blank `COMMON //`, `DATA`, labeled `DO`, and `FORMAT`.
- `tests/` — `megatest.f`, `megatest.f90`, `positive/`, `negative/`, and
  golden `ast/` trees.

## References

- ISO/IEC 1539:1991 (Fortran 90), §3 (Characters, Lexical Tokens, and Source
  Form), §4–§12.
- A. H. J. Sale, "The Classification of FORTRAN Statements", *The Computer
  Journal*, Vol. 14, No. 1, January 1971, pp. 10–12.
