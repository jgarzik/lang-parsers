# lang-parsers

Educational, self-contained POSIX `lex`/`yacc` parsers for five real-world
programming languages, built for compiler-construction study and reference.

Every grammar builds cleanly with **0 shift/reduce** and **0 reduce/reduce**
conflicts, targets portable POSIX.1-2017 `lex` and `yacc` (`flex`, `bison -y`,
`byacc`, or `posixutils-rs`), constructs a tagged-union AST with Graphviz DOT
export, and runs leak-free under AddressSanitizer and UndefinedBehaviorSanitizer.

## Supported languages

| Language | Standard | Directory | Key parsing technique |
| --- | --- | --- | --- |
| C | ISO/IEC 9899:1999 (C99) | [`c/`](c/README.md) | Scoped `typedef` symbol table (lexer hack) |
| Fortran | ISO/IEC 1539:1991 (F90) | [`fortran/`](fortran/README.md) | Sale statement classifier, free & fixed form |
| JavaScript | ECMA-262 5.1 (ES5.1) | [`javascript/`](javascript/README.md) | Delimiter-stack ASI and RegExp/Div shim |
| Python | Python 3.12 | [`python/`](python/README.md) | `<BOL>` indentation queue, soft keywords, PEP 701 |
| SQL | ISO/IEC 9075:1999 (SQL:1999) | [`sql/`](sql/README.md) | 1-token lookahead shim (`base_yylex`) |

Each language directory is standalone with zero cross-directory C dependencies,
so students can copy and compile any single parser on its own.

## Scope and non-goals

- **Goal**: Standards-faithful lexical analysis, LALR(1) parsing, and AST
  construction with clear, readable grammars and curated examples.
- **Non-goal**: Semantic type checking, bytecode or machine-code generation,
  preprocessing (C99 parses preprocessed translation units with optional
  `#line` directives), or runtime execution.

## Quick start

Prerequisites: a C99 compiler (`cc`, `gcc`, or `clang`), POSIX `lex` and
`yacc` (such as `flex` and `bison`/`byacc`), and Python 3 for the test runner.

```sh
# Build all five parsers
make

# Run positive, negative, golden AST, and CLI tests
make check

# Parse an example file (exit 0 on success, silent unless flags are given)
./c/parser c/examples/quicksort.c
./python/parser --ast python/examples/graph_bfs.py
./sql/parser --dot sql/examples/analytics_olap.sql | dot -Tsvg -o sql_ast.svg
./javascript/parser --tokens javascript/examples/regex_tokenizer.js
./fortran/parser --fixed fortran/examples/legacy_gauss.f
```

All five parsers share one CLI:

```text
parser [--ast | --dot | --tokens | --help] [file]
```

Pass a filename or pipe source on `stdin`. Diagnostics follow
`file:line[:col]: error: message` on `stderr`. Fortran additionally accepts
`--fixed` and `--free` to override extension-based form detection.

Override `LEX` and `YACC` to test alternate generators:

```sh
make LEX=flex YACC=byacc clean all check
```

## Documentation

- [DESIGN.md](DESIGN.md): Cross-language parser architecture, LALR(1)
  disambiguation techniques, and memory-management invariants.
- [CONTRIBUTING.md](CONTRIBUTING.md): Developer setup, sanitizer checks,
  conflict reports, native compiler syntax oracles, and test conventions.
- Per-language guides: [c/README.md](c/README.md),
  [fortran/README.md](fortran/README.md),
  [javascript/README.md](javascript/README.md),
  [python/README.md](python/README.md), [sql/README.md](sql/README.md).

## License

MIT — see [LICENSE](LICENSE).
