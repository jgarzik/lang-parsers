# lang-parsers

A collection of lex/yacc parsers for various programming languages.

## Prerequisites

This project requires `lex` and `yacc` from the `posixutils-rs` project.
By default, the Makefile expects these binaries at:
- `../posixutils-rs/target/release/lex`
- `../posixutils-rs/target/release/yacc`

You can override these by setting the `LEX` and `YACC` environment variables.

## Building

```bash
# Build all parsers
make

# Build a specific language parser
make python

# Run tests
make check

# Clean build artifacts
make clean

# Show help
make help
```

## Supported Languages

- **Python 3.9** (`python/`) - Full syntax support including:
  - Type annotations (PEP 526)
  - Walrus operator `:=` (PEP 572)
  - Async/await syntax
  - f-strings, comprehensions, decorators

## Directory Structure

Each language parser follows this pattern:

```
$lang/
  - $lang.l      # Lexical analyzer definition
  - $lang.y      # Yacc parser definition
  - tests/       # Directory containing test cases
    - test1.$ext # Example test case file
    - test2.$ext # Another example test case file
```

## Usage

Each parser reads source code from stdin and validates the syntax:

```bash
# Parse a Python file
./python/parser < python/tests/hello.py

# Check exit status (0 = success, non-zero = parse error)
echo $?
```

