# Python 3.9 parser

Portable POSIX `lex`/`yacc` parser for Python 3.9 syntax (PEP 526 type
annotations, PEP 570 positional-only `/`, PEP 572 assignment expressions `:=`,
PEP 614 relaxed decorators).

## Build and usage

Build standalone from this directory or via the top-level `Makefile`:

```sh
# Standalone build
yacc -d python39.y && lex python.l && cc -std=c99 -D_POSIX_C_SOURCE=200809L \
  -O2 -o parser lex.yy.c y.tab.c ast.c

# Or from repository root
make python
```

Run the parser on a file or standard input:

```sh
./parser examples/binary_search.py            # quiet validation (exit 0/1)
./parser --ast examples/graph_bfs.py          # print ASCII AST
./parser --dot examples/binary_search.py | dot -Tsvg -o ast.svg
./parser --tokens examples/async_pipeline.py  # dump lexer tokens
./parser < tests/megatest.py                  # read from stdin
```

## Grammar highlights for study

- **0 shift/reduce, 0 reduce/reduce conflicts**: All expression precedence is
  stratified in `python39.y` (zero `%left`/`%right` declarations). Chained
  comparisons (`a < b < c`) produce a flat `COMPARE` AST node, and `comp_if`
  uses `comp_if_test` (`test_nocond`) so `[x for x in xs if a if b]` parses
  unambiguously.
- **Portable `<BOL>` indentation state machine**: `python.l` uses an exclusive
  `<BOL>` start condition plus a small `yylex()` token-queue wrapper over
  `yylex_raw()` to synthesize `INDENT`, `DEDENT`, `NEWLINE`, and `ENDMARKER`
  without non-POSIX `<<EOF>>`, `input()`, or `unput()`. Bracket depth
  (`paren_depth`) suppresses newlines inside `()`, `[]`, and `{}`.
- **1-element tuples and trailing commas**: Non-recursive `opt_comma` rules
  preserve `(1,)` as `TUPLE` vs. `(1)` as `INT` while rejecting invalid
  duplicate commas like `[1,,]` or `from m import a,`.
- **F-strings boundary**: Formatted string literals (`f"..."`) are lexed as
  `STRING` tokens; inner `{expr}` interpolation is not recursively parsed.

## Examples and tests

- `examples/binary_search.py` — PEP 526 annotations, PEP 570 `/`, walrus `:=`,
  slicing.
- `examples/async_pipeline.py` — `async`/`await` and PEP 614 relaxed
  decorators.
- `examples/graph_bfs.py` — classes, comprehensions, chained comparisons,
  exception handling.
- `tests/` — `megatest.py`, `positive/`, `negative/`, and golden `ast/` trees.

## References

- Python 3.9 Language Reference, Lexical Analysis (§2) and Full Grammar
  Specification (`Grammar/python.gram`).
- PEP 526, PEP 570, PEP 572, PEP 614, PEP 617.
