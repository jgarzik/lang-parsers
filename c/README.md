# C99 parser

Portable POSIX `lex`/`yacc` parser for ISO/IEC 9899:1999 (C99), following
ISO C99 Annex A and the classic Jeff Lee / Jutta Degener ANSI/ISO C grammar.

## Build and usage

Build standalone from this directory or via the top-level `Makefile`:

```sh
# Standalone build
yacc -d c99.y && lex c.l && cc -std=c99 -D_POSIX_C_SOURCE=200809L -O2 \
  -o parser lex.yy.c y.tab.c ast.c

# Or from repository root
make c
```

Run the parser on a file or standard input:

```sh
./parser examples/quicksort.c             # quiet validation (exit 0/1)
./parser --ast examples/linked_list.c     # print ASCII AST
./parser --dot examples/quicksort.c | dot -Tsvg -o ast.svg
./parser --tokens examples/matrix_vla.c   # dump lexer tokens
./parser < tests/megatest.c               # read from stdin
```

## Grammar highlights for study

- **0 shift/reduce, 0 reduce/reduce conflicts**: Expression precedence is
  encoded directly by grammar stratification (`c99.y`, C99 §6.5). The only
  precedence directive is `%nonassoc LOWER_THAN_ELSE` / `KW_ELSE` for the
  canonical dangling-`else` rule (C99 §6.8.4.1).
- **Scoped `typedef-name` lexer hack (C99 §6.7.7)**: C is not context-free
  because `T * x;` is either a declaration or a multiplication depending on
  whether `T` is a `typedef`. `ast.c` maintains a scoped symbol table that
  `c.l` queries to emit `TYPEDEF_NAME` vs. `IDENTIFIER`.
- **Conflict-free specifier factoring (C99 §6.7.2 & §6.7.5.3p11)**:
  `declaration_specifiers` splits builtin types (`int`, `unsigned`, ...) from
  unique types (`struct`, `union`, `enum`, `TYPEDEF_NAME`), and
  `paren_declarator` encodes C99 §6.7.5.3p11 so inner-scope shadowing
  (`int T = 1;`) and parameter types (`void f(int (T));`) parse with zero
  conflicts.
- **Preprocessed input boundary**: The parser targets post-preprocessed C99
  translation units (Phase 7) and accepts `#line` / `#` line markers.

## Examples and tests

- `examples/linked_list.c` — typedefs, structs, compound literals, designated
  initializers.
- `examples/matrix_vla.c` — VLAs, `restrict`, `static` array bounds, `_Bool`,
  `inline`.
- `examples/quicksort.c` — function-pointer typedefs and recursion.
- `tests/` — `megatest.c`, `positive/`, `negative/`, and golden `ast/` trees.

## References

- ISO/IEC 9899:1999, Annex A (Language syntax summary).
- Jeff Lee (1985) and Jutta Degener (1995), ANSI/ISO C Yacc grammar.
- Aho, Lam, Sethi, Ullman, *Compilers: Principles, Techniques, and Tools*
  (2nd ed.), §4.8.
