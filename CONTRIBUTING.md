# Contributing

Contributions that improve standards conformance, grammar clarity, test
coverage, or example quality are welcome.

## Development setup

Install a C99 compiler, POSIX `lex`/`yacc`, Python 3, Graphviz (`dot`), and
optional native compiler oracles:

```sh
# Debian / Ubuntu
sudo apt-get install flex bison byacc gcc gfortran python3 nodejs graphviz
```

## Build and verification targets

Run builds and test suites with `nice` on shared or interactive machines:

```sh
# Build all five parsers (strict -Wall -Wextra on hand-written C)
nice make all

# Run positive, negative, golden AST, and CLI tests
nice make check

# Run tests for a single language verbosely
nice python3 tools/run_tests.py --lang sql -v

# Verify 0 S/R and 0 R/R conflicts across all five grammars
nice make conflicts

# Build and test under ASan, UBSan, and LeakSanitizer (detect_leaks=1)
nice make asan

# Cross-check positive tests and examples against native compilers
nice make syntax

# Verify POSIX yacc portability with byacc
nice make clean && nice make LEX=flex YACC=byacc all check

# Clean all generated build artifacts
nice make clean
```

## Testing and debugging a single parser

Each parser accepts `--ast`, `--dot`, `--tokens`, and `--help`:

```sh
# Inspect the token stream
./python/parser --tokens python/tests/positive/edge_cases.py

# Inspect the indented AST
./c/parser --ast c/tests/ast/typedef_scoping.c

# Render a Graphviz DOT AST
./fortran/parser --dot fortran/examples/matrix_stats.f90 | dot -Tsvg -o ast.svg
```

To inspect LALR(1) states when modifying a grammar, run `yacc -d -v` inside the
language directory and examine `y.output` (remove `y.output` before
committing).

## Directory conventions

Each language directory (`c/`, `fortran/`, `javascript/`, `python/`, `sql/`)
is self-contained:

```text
{lang}/
  README.md          Language-specific guide and standard references
  ast.h, ast.c       Tagged-union AST, printer, DOT export, memory cleanup
  {lang}.l / .c      Lexer or tokenizer + uniform CLI main()
  {lang}.y           Portable POSIX yacc grammar
  examples/          Curated, realistic standalone example programs
  tests/
    megatest.{ext}   Broad syntax coverage suite
    positive/        Targeted valid edge cases
    negative/        Must-reject syntax and lexical error cases
    ast/             Golden AST pairs ({name}.{ext} + {name}.ast)
```

## Guidelines

- Keep every `{lang}/` directory standalone with no cross-directory C
  dependencies.
- Stay within portable POSIX.1-2017 `lex` and `yacc`; verify changes with both
  `bison -y` and `byacc`.
- Maintain **0 shift/reduce** and **0 reduce/reduce** conflicts across all
  five grammars.
- Add a negative test or golden AST test when fixing a parser bug.
- Format code and documentation for an 80-column terminal, and run
  `make clean` before committing so generated files (`lex.yy.c`, `y.tab.*`,
  `*.o`, `parser`) stay untracked.
