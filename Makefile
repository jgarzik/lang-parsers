# lang-parsers - Lex/Yacc parsers for various programming languages
#
# Default lex and yacc from posixutils-rs
LEX = ../posixutils-rs/target/release/lex
YACC = ../posixutils-rs/target/release/yacc
CC = cc
CFLAGS = -Wall -O2

# All language parsers
LANGUAGES = python c fortran javascript sql

# Default target: build all parsers
.PHONY: all
all: $(LANGUAGES)

# Python parser
.PHONY: python
python: python/parser

python/parser: python/lex.yy.c python/y.tab.c python/ast.c
	$(CC) $(CFLAGS) -o $@ python/lex.yy.c python/y.tab.c python/ast.c

python/lex.yy.c: python/python.l python/y.tab.h
	cd python && $(abspath $(LEX)) python.l

python/y.tab.c python/y.tab.h: python/python39.y
	cd python && $(abspath $(YACC)) -d python39.y

# C parser
.PHONY: c
c: c/parser

c/parser: c/lex.yy.c c/y.tab.c c/ast.c
	$(CC) $(CFLAGS) -o $@ c/lex.yy.c c/y.tab.c c/ast.c

c/lex.yy.c: c/c.l c/y.tab.h
	cd c && $(abspath $(LEX)) c.l

c/y.tab.c c/y.tab.h: c/c99.y
	cd c && $(abspath $(YACC)) -d c99.y

# Fortran parser (custom tokenizer, not lex)
.PHONY: fortran
fortran: fortran/parser

fortran/parser: fortran/tokenizer.c fortran/y.tab.c fortran/ast.c fortran/tokenizer.h fortran/ast.h
	$(CC) $(CFLAGS) -o $@ fortran/tokenizer.c fortran/y.tab.c fortran/ast.c

fortran/y.tab.c fortran/y.tab.h: fortran/fortran90.y
	cd fortran && $(abspath $(YACC)) -d fortran90.y

# JavaScript parser (ES5.1)
.PHONY: javascript
javascript: javascript/parser

javascript/parser: javascript/lex.yy.c javascript/y.tab.c javascript/ast.c javascript/js_shim.c
	$(CC) $(CFLAGS) -o $@ javascript/lex.yy.c javascript/y.tab.c javascript/ast.c javascript/js_shim.c

javascript/lex.yy.c: javascript/js.l javascript/y.tab.h
	cd javascript && $(abspath $(LEX)) js.l

javascript/y.tab.c javascript/y.tab.h: javascript/es51.y
	cd javascript && $(abspath $(YACC)) -d es51.y

# SQL parser
.PHONY: sql
sql: sql/parser

sql/parser: sql/lex.yy.c sql/y.tab.c sql/ast.c
	$(CC) $(CFLAGS) -o $@ sql/lex.yy.c sql/y.tab.c sql/ast.c

sql/lex.yy.c: sql/sql.l sql/y.tab.h
	cd sql && $(abspath $(LEX)) sql.l

sql/y.tab.c sql/y.tab.h: sql/sql99.y
	cd sql && $(abspath $(YACC)) -d sql99.y

# Run tests
.PHONY: check
check: all
	@echo "=== Running Python parser tests ==="
	@for f in python/tests/*.py; do \
		printf "Testing $$f... "; \
		if python/parser < "$$f" >/dev/null 2>&1; then \
			echo "OK"; \
		else \
			echo "FAILED"; \
			exit 1; \
		fi; \
	done
	@echo "=== Running C parser tests ==="
	@for f in c/tests/*.c; do \
		printf "Testing $$f... "; \
		if c/parser < "$$f" >/dev/null 2>&1; then \
			echo "OK"; \
		else \
			echo "FAILED"; \
			exit 1; \
		fi; \
	done
	@echo "=== Running Fortran parser tests ==="
	@for f in fortran/tests/*.f90 fortran/tests/*.f; do \
		[ -e "$$f" ] || continue; \
		printf "Testing $$f... "; \
		if fortran/parser "$$f" >/dev/null 2>&1; then \
			echo "OK"; \
		else \
			echo "FAILED"; \
			exit 1; \
		fi; \
	done
	@echo "=== Running JavaScript parser tests ==="
	@for f in javascript/tests/*.js; do \
		printf "Testing $$f... "; \
		if javascript/parser < "$$f" >/dev/null 2>&1; then \
			echo "OK"; \
		else \
			echo "FAILED"; \
			exit 1; \
		fi; \
	done
	@echo "=== Running SQL parser tests ==="
	@for f in sql/tests/*.sql; do \
		printf "Testing $$f... "; \
		if sql/parser < "$$f" >/dev/null 2>&1; then \
			echo "OK"; \
		else \
			echo "FAILED"; \
			exit 1; \
		fi; \
	done
	@echo "=== All tests passed ==="

# Syntax check megatest files with native compilers
.PHONY: syntax
syntax:
	@echo "=== Python syntax check ==="
	@python3 -m py_compile python/tests/megatest.py && echo "python/tests/megatest.py: OK"
	@echo "=== C syntax check ==="
	@gcc -std=c99 -fsyntax-only c/tests/megatest.c && echo "c/tests/megatest.c: OK"
	@echo "=== Fortran syntax check ==="
	@gfortran -std=legacy -fsyntax-only fortran/tests/megatest.f && echo "fortran/tests/megatest.f: OK"
	@gfortran -std=f95 -fsyntax-only fortran/tests/megatest.f90 && echo "fortran/tests/megatest.f90: OK"
	@echo "=== JavaScript syntax check ==="
	@node --check javascript/tests/megatest.js && echo "javascript/tests/megatest.js: OK"
	@echo "=== All syntax checks passed ==="

# Clean build artifacts
.PHONY: clean
clean:
	rm -f python/parser
	rm -f python/lex.yy.c
	rm -f python/y.tab.c python/y.tab.h
	rm -f python/y.output
	rm -f python/*.o
	rm -f c/parser
	rm -f c/lex.yy.c
	rm -f c/y.tab.c c/y.tab.h
	rm -f c/y.output
	rm -f c/*.o
	rm -f fortran/parser
	rm -f fortran/y.tab.c fortran/y.tab.h
	rm -f fortran/y.output
	rm -f fortran/*.o
	rm -f javascript/parser
	rm -f javascript/lex.yy.c
	rm -f javascript/y.tab.c javascript/y.tab.h
	rm -f javascript/y.output
	rm -f javascript/*.o
	rm -f sql/parser
	rm -f sql/lex.yy.c
	rm -f sql/y.tab.c sql/y.tab.h
	rm -f sql/y.output
	rm -f sql/*.o
	rm -f *.mod  # Fortran module files from 'make syntax'

# Help target
.PHONY: help
help:
	@echo "lang-parsers - Lex/Yacc parsers for various programming languages"
	@echo ""
	@echo "Targets:"
	@echo "  make        - Build all parsers"
	@echo "  make check  - Run parser tests"
	@echo "  make syntax - Syntax check megatests with native compilers"
	@echo "  make clean  - Remove generated files"
	@echo "  make help   - Show this help message"
	@echo ""
	@echo "Languages:"
	@echo "  python      - Python 3.9 parser"
	@echo "  c           - C99 parser"
	@echo "  fortran     - Fortran 90 parser"
	@echo "  javascript  - JavaScript ES5.1 parser"
	@echo "  sql         - SQL:1999 parser"
	@echo ""
	@echo "Configuration:"
	@echo "  LEX=$(LEX)"
	@echo "  YACC=$(YACC)"
	@echo "  CC=$(CC)"
