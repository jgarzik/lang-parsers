# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build Commands

```bash
make              # Build all parsers
make python       # Build Python 3.9 parser
make c            # Build C99 parser
make fortran      # Build Fortran 90 parser
make check        # Run all parser tests
make clean        # Remove generated files
```

**Prerequisites**: `lex` and `yacc` from `posixutils-rs` at `../posixutils-rs/target/release/`. Override with `LEX` and `YACC` env vars.

## Testing

Megatest files in `{lang}/tests/` exercise all syntax features. Manual testing:
```bash
python/parser < file.py       # stdin
c/parser < file.c             # stdin
fortran/parser file.f90       # filename argument (not stdin)
```

## git

ALWAYS ASK FIRST before git commit or git add

## Architecture

POSIX lex/yacc parsers generating tagged-union ASTs. Each language has:
- `{lang}.l` or `tokenizer.c` → lexer
- `{lang}.y` → grammar
- `ast.h/ast.c` → AST node types and constructors

**Fortran differs**: Hand-written tokenizer (not lex) because keywords are not reserved and source form (free vs fixed) affects lexing. Auto-detects from extension (.f90 = free, .f = fixed).

**Python lexer complexity**: Indentation state machine generates INDENT/DEDENT tokens. `paren_depth` tracking suppresses indentation inside parentheses.
