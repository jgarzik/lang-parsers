# CLAUDE.md

Guidance for coding agents working in `lang-parsers`.

## Overview

Self-contained, portable POSIX.1-2017 `lex`/`yacc` parsers for five languages:
C99 (`c/`), Fortran 90 (`fortran/`), JavaScript ES5.1 (`javascript/`),
Python 3.12 (`python/`), and SQL:1999 (`sql/`). Each parser builds with 0 S/R
and 0 R/R conflicts and exposes the uniform CLI
`[--ast | --dot | --tokens | --help] [file]` (plus `--fixed`/`--free` on
Fortran).

See [DESIGN.md](DESIGN.md) for architecture and
[CONTRIBUTING.md](CONTRIBUTING.md) for full developer workflows.

## Commands

```sh
make all                                   # Build all five parsers
make c | fortran | javascript | python | sql
make check                                 # Run full test suite
python3 tools/run_tests.py --lang sql -v   # Run one language verbosely
make asan                                  # ASan + UBSan + LSan (detect_leaks=1)
make conflicts                             # Report S/R and R/R counts
make syntax                                # Cross-check with native compilers
make LEX=flex YACC=byacc clean all check   # Verify byacc portability
make clean                                 # Remove all generated files
```

## Invariants

- Keep every `{lang}/` directory completely self-contained (zero shared C code
  across directories).
- Use strictly portable POSIX `lex` and `yacc` (no Flex `%option` or `<<EOF>>`,
  no Bison `%empty`, `%precedence`, `%glr-parser`, or `%destructor`).
- Keep 0 S/R and 0 R/R conflicts, 0 warnings under `-Wall -Wextra` on
  hand-written C, and 0 leaks under `make asan`.
- Do not hardcode local filesystem paths in build files or docs.
- Update the affected `{lang}/README.md` or root docs alongside code changes.
