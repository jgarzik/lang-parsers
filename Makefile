# lang-parsers - Lex/Yacc parsers for various programming languages
#
# Default lex and yacc from posixutils-rs
LEX = ../posixutils-rs/target/release/lex
YACC = ../posixutils-rs/target/release/yacc
CC = cc
CFLAGS = -Wall -O2

# All language parsers
LANGUAGES = python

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

python/y.tab.c python/y.tab.h: python/python.y
	cd python && $(abspath $(YACC)) -d python.y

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
	@echo "=== All tests passed ==="

# Clean build artifacts
.PHONY: clean
clean:
	rm -f python/parser
	rm -f python/lex.yy.c
	rm -f python/y.tab.c python/y.tab.h
	rm -f python/y.output
	rm -f python/*.o

# Help target
.PHONY: help
help:
	@echo "lang-parsers - Lex/Yacc parsers for various programming languages"
	@echo ""
	@echo "Targets:"
	@echo "  make        - Build all parsers"
	@echo "  make check  - Run parser tests"
	@echo "  make clean  - Remove generated files"
	@echo "  make help   - Show this help message"
	@echo ""
	@echo "Languages:"
	@echo "  python      - Python 3.9 parser"
	@echo ""
	@echo "Configuration:"
	@echo "  LEX=$(LEX)"
	@echo "  YACC=$(YACC)"
	@echo "  CC=$(CC)"
