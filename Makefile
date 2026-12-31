# lang-parsers - Portable POSIX lex/yacc parsers for five languages
#
# Uses standard system lex and yacc by default. Override LEX and YACC
# to build with alternate implementations (e.g. flex, bison, byacc, or
# posixutils-rs).

LEX ?= lex
YACC ?= yacc
YACCFLAGS ?= -d
CC ?= cc
CFLAGS ?= -O2

CSTD = -std=c99 -D_POSIX_C_SOURCE=200809L
WARN_HAND = -Wall -Wextra
WARN_GEN = -Wall -Wno-unused-function -Wno-sign-compare \
           -Wno-unused-parameter

CFLAGS_HAND = $(CSTD) $(WARN_HAND) $(CFLAGS)
CFLAGS_GEN = $(CSTD) $(WARN_GEN) $(CFLAGS)
LDFLAGS ?=

LANGUAGES = c fortran javascript python sql

.PHONY: all $(LANGUAGES) check asan syntax conflicts clean help

all: $(LANGUAGES)

# ---------------------------------------------------------------------------
# C99 parser
# ---------------------------------------------------------------------------

c: c/parser

c/parser: c/lex.yy.o c/y.tab.o c/ast.o
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ c/lex.yy.o c/y.tab.o c/ast.o

c/lex.yy.o: c/lex.yy.c c/y.tab.h c/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ c/lex.yy.c

c/y.tab.o: c/y.tab.c c/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ c/y.tab.c

c/ast.o: c/ast.c c/ast.h
	$(CC) $(CFLAGS_HAND) -c -o $@ c/ast.c

c/lex.yy.c: c/c.l c/y.tab.h
	cd c && $(LEX) c.l

c/y.tab.c c/y.tab.h: c/c99.y
	cd c && $(YACC) $(YACCFLAGS) c99.y

# ---------------------------------------------------------------------------
# Fortran 90 parser (custom hand-written tokenizer, POSIX yacc grammar)
# ---------------------------------------------------------------------------

fortran: fortran/parser

fortran/parser: fortran/tokenizer.o fortran/y.tab.o fortran/ast.o
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ \
		fortran/tokenizer.o fortran/y.tab.o fortran/ast.o

fortran/tokenizer.o: fortran/tokenizer.c fortran/tokenizer.h \
                     fortran/y.tab.h fortran/ast.h
	$(CC) $(CFLAGS_HAND) -c -o $@ fortran/tokenizer.c

fortran/y.tab.o: fortran/y.tab.c fortran/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ fortran/y.tab.c

fortran/ast.o: fortran/ast.c fortran/ast.h
	$(CC) $(CFLAGS_HAND) -c -o $@ fortran/ast.c

fortran/y.tab.c fortran/y.tab.h: fortran/fortran90.y
	cd fortran && $(YACC) $(YACCFLAGS) fortran90.y

# ---------------------------------------------------------------------------
# JavaScript ES5.1 parser
# ---------------------------------------------------------------------------

javascript: javascript/parser

javascript/parser: javascript/lex.yy.o javascript/y.tab.o \
                   javascript/ast.o javascript/js_shim.o
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ \
		javascript/lex.yy.o javascript/y.tab.o \
		javascript/ast.o javascript/js_shim.o

javascript/lex.yy.o: javascript/lex.yy.c javascript/y.tab.h javascript/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ javascript/lex.yy.c

javascript/y.tab.o: javascript/y.tab.c javascript/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ javascript/y.tab.c

javascript/ast.o: javascript/ast.c javascript/ast.h
	$(CC) $(CFLAGS_HAND) -c -o $@ javascript/ast.c

javascript/js_shim.o: javascript/js_shim.c javascript/y.tab.h \
                      javascript/ast.h
	$(CC) $(CFLAGS_HAND) -c -o $@ javascript/js_shim.c

javascript/lex.yy.c: javascript/js.l javascript/y.tab.h
	cd javascript && $(LEX) js.l

javascript/y.tab.c javascript/y.tab.h: javascript/es51.y
	cd javascript && $(YACC) $(YACCFLAGS) es51.y

# ---------------------------------------------------------------------------
# Python 3.12 parser
# ---------------------------------------------------------------------------

python: python/parser

python/parser: python/lex.yy.o python/y.tab.o python/ast.o
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ \
		python/lex.yy.o python/y.tab.o python/ast.o

python/lex.yy.o: python/lex.yy.c python/y.tab.h python/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ python/lex.yy.c

python/y.tab.o: python/y.tab.c python/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ python/y.tab.c

python/ast.o: python/ast.c python/ast.h
	$(CC) $(CFLAGS_HAND) -c -o $@ python/ast.c

python/lex.yy.c: python/python.l python/y.tab.h
	cd python && $(LEX) python.l

python/y.tab.c python/y.tab.h: python/python312.y
	cd python && $(YACC) $(YACCFLAGS) python312.y

# ---------------------------------------------------------------------------
# SQL:1999 parser
# ---------------------------------------------------------------------------

sql: sql/parser

sql/parser: sql/lex.yy.o sql/y.tab.o sql/ast.o
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ sql/lex.yy.o sql/y.tab.o sql/ast.o

sql/lex.yy.o: sql/lex.yy.c sql/y.tab.h sql/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ sql/lex.yy.c

sql/y.tab.o: sql/y.tab.c sql/ast.h
	$(CC) $(CFLAGS_GEN) -c -o $@ sql/y.tab.c

sql/ast.o: sql/ast.c sql/ast.h
	$(CC) $(CFLAGS_HAND) -c -o $@ sql/ast.c

sql/lex.yy.c: sql/sql.l sql/y.tab.h
	cd sql && $(LEX) sql.l

sql/y.tab.c sql/y.tab.h: sql/sql99.y
	cd sql && $(YACC) $(YACCFLAGS) sql99.y

# ---------------------------------------------------------------------------
# Testing, sanitizers, oracle syntax checks, conflict reports
# ---------------------------------------------------------------------------

check: all
	python3 tools/run_tests.py

asan: clean
	$(MAKE) CFLAGS="-g -O1 -fsanitize=address,undefined -fno-omit-frame-pointer" \
		LDFLAGS="-fsanitize=address,undefined" all
	ASAN_OPTIONS=detect_leaks=1 python3 tools/run_tests.py
	$(MAKE) clean

syntax:
	@echo "=== Native compiler syntax checks ==="
	@if command -v gcc >/dev/null 2>&1; then \
		for f in c/tests/*.c c/tests/positive/*.c c/examples/*.c; do \
			[ -e "$$f" ] || continue; \
			gcc -std=c99 -fsyntax-only "$$f" || exit 1; \
		done; \
		echo "C99 (gcc): OK"; \
	else echo "C99 (gcc): skipped (gcc not installed)"; fi
	@if command -v gfortran >/dev/null 2>&1; then \
		for f in fortran/tests/*.f fortran/tests/positive/*.f \
		         fortran/examples/*.f; do \
			[ -e "$$f" ] || continue; \
			gfortran -std=legacy -fsyntax-only "$$f" || exit 1; \
		done; \
		for f in fortran/tests/*.f90 fortran/tests/positive/*.f90 \
		         fortran/examples/*.f90; do \
			[ -e "$$f" ] || continue; \
			gfortran -std=f95 -fsyntax-only "$$f" || exit 1; \
		done; \
		rm -f *.mod; \
		echo "Fortran 90 (gfortran): OK"; \
	else echo "Fortran 90 (gfortran): skipped (gfortran not installed)"; fi
	@if command -v node >/dev/null 2>&1; then \
		for f in javascript/tests/*.js javascript/tests/positive/*.js \
		         javascript/examples/*.js; do \
			[ -e "$$f" ] || continue; \
			node --check "$$f" || exit 1; \
		done; \
		echo "JavaScript ES5.1 (node): OK"; \
	else echo "JavaScript ES5.1 (node): skipped (node not installed)"; fi
	@if command -v python3 >/dev/null 2>&1; then \
		for f in python/tests/*.py python/tests/positive/*.py \
		         python/examples/*.py; do \
			[ -e "$$f" ] || continue; \
			python3 -c "import ast, sys; ast.parse(open(sys.argv[1], encoding='utf-8').read(), sys.argv[1])" "$$f" || exit 1; \
		done; \
		echo "Python 3.12 (python3): OK"; \
	else echo "Python 3.12 (python3): skipped (python3 not installed)"; fi

conflicts:
	@for pair in c:c99.y fortran:fortran90.y javascript:es51.y \
	             python:python312.y sql:sql99.y; do \
		lang=$${pair%%:*}; yfile=$${pair#*:}; \
		echo "=== $$lang ($$yfile) ==="; \
		(cd "$$lang" && $(YACC) -d "$$yfile") || exit 1; \
	done

clean:
	for lang in $(LANGUAGES); do \
		rm -f "$$lang/parser" "$$lang/lex.yy.c" \
		      "$$lang/y.tab.c" "$$lang/y.tab.h" "$$lang/y.output" \
		      "$$lang"/*.o; \
	done
	rm -f *.mod
	rm -rf python/tests/__pycache__ python/tests/positive/__pycache__ \
	       python/examples/__pycache__

help:
	@echo "lang-parsers - Portable POSIX lex/yacc parsers"
	@echo ""
	@echo "Targets:"
	@echo "  make           - Build all five parsers"
	@echo "  make <lang>    - Build one parser (c|fortran|javascript|python|sql)"
	@echo "  make check     - Run positive, negative, and golden AST tests"
	@echo "  make asan      - Build and test with AddressSanitizer + UBSan"
	@echo "  make syntax    - Cross-check test/example files with native tools"
	@echo "  make conflicts - Check yacc shift/reduce and reduce/reduce reports"
	@echo "  make clean     - Remove generated and build files"
	@echo ""
	@echo "Configuration (override on command line or environment):"
	@echo "  LEX=$(LEX)"
	@echo "  YACC=$(YACC)"
	@echo "  CC=$(CC)"
	@echo "  CFLAGS=$(CFLAGS)"
