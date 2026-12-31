# Python 3.12 parser

Portable POSIX `lex`/`yacc` parser for Python 3.12 syntax, covering PEP 526
type annotations, PEP 570 positional-only `/`, PEP 572 walrus `:=`, PEP 614
relaxed decorators, PEP 634 structural pattern matching (`match`/`case`),
Python 3.10 parenthesized `with`, PEP 646 variadic generics, PEP 654 `except*`
exception groups, PEP 695 type parameters and `type` aliases, and PEP 701
formalized f-strings. The grammar builds with **0 shift/reduce** and
**0 reduce/reduce** conflicts.

## Quick start

Build standalone from this directory or via the top-level `Makefile`:

```sh
yacc -d python312.y && lex python.l && cc -std=c99 -D_POSIX_C_SOURCE=200809L \
  -O2 -o parser lex.yy.c y.tab.c ast.c

# Or from repository root
make python
```

Run the parser on a file or standard input:

```sh
./parser examples/pattern_matching_312.py     # quiet validation (exit 0/1)
./parser --ast examples/graph_bfs.py          # print ASCII AST
./parser --dot examples/binary_search.py | dot -Tsvg -o ast.svg
./parser --tokens examples/async_pipeline.py  # dump lexer tokens
./parser < tests/megatest.py                  # read from stdin
```

## Architecture

```text
  .py source ──> python.l (yylex_raw) ──> Layer 1: <BOL> INDENT/DEDENT queue
                     │                             │
              PEP 701 f-string stack               v
              (FSTRING_START/MIDDLE/END)  Layer 2: soft-keyword lookahead
                                                   (match, case, type)
                                                   │
                                                   v
                                          python312.y (LALR(1) parser)
                                                   │
                                                   v
                                          ast.c (arena AST + DOT)
```

### Grammar highlights for study

- **0 shift/reduce, 0 reduce/reduce conflicts**: All expression precedence is
  stratified in `python312.y` (zero `%left`/`%right` declarations). Chained
  comparisons (`a < b < c`) produce a flat `COMPARE` AST node, and `comp_if`
  takes `or_expr` (`test_nocond`) so `[x for x in xs if a if b]` is
  unambiguous.
- **Portable `<BOL>` indentation state machine**: `python.l` uses an exclusive
  `<BOL>` start condition and token queue over `yylex_raw()` to synthesize
  `INDENT`, `DEDENT`, `NEWLINE`, and `ENDMARKER` without Flex-only `<<EOF>>`,
  `input()`, or `unput()`.
- **Soft keywords (`match`, `case`, `type`) in LALR(1)**: Layer 2 of `yylex()`
  buffers logical-line lookahead so `match`, `case`, and `type` emit keyword
  tokens only in statement-header positions (tracking active `match` block
  indentation for `case`), while remaining ordinary identifiers everywhere
  else (`match = 1`, `type(x)`, `def match(case): ...`).
- **PEP 701 tokenized f-strings**: A unified lexer context stack handles
  arbitrary f-string nesting, reused quotes (`f"{d["k"]}"`), comments and
  newlines inside `{...}`, debug `=`, `!r`/`!s`/`!a` conversions, and nested
  dynamic format specs (`f"{v:{w}.{p}f}"`).
- **Parenthesized `with` without conflicts**: `with_items_as` shares the
  `testlist_named_rest` prefix with parenthesized tuples until `as` appears,
  while `with (a, b):` unpacks in `make_with_stmt()`.

## Examples and tests

- `examples/pattern_matching_312.py` — `match`/`case`, `except*`, `type`
  aliases, generic classes/functions, PEP 701 f-strings, parenthesized `with`.
- `examples/binary_search.py` — PEP 526 annotations, PEP 570 `/`, walrus `:=`.
- `examples/async_pipeline.py` — `async`/`await` and PEP 614 decorators.
- `examples/graph_bfs.py` — classes, comprehensions, chained comparisons.
- `tests/` — `megatest.py`, `positive/`, `negative/`, and golden `ast/` trees.

## References

- Python 3.12 Language Reference, Lexical Analysis (§2) and Full Grammar
  Specification (`Grammar/python.gram`).
- PEPs 526, 570, 572, 614, 617, 634, 646, 654, 695, 701.
