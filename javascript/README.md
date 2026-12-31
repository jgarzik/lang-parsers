# JavaScript ES5.1 parser

Portable POSIX `lex`/`yacc` parser for ECMAScript 5.1 (ECMA-262 5.1 Annex A),
paired with a token shim (`js_shim.c`) for Automatic Semicolon Insertion (ASI)
and lexical goal switching (`InputElementDiv` vs. `InputElementRegExp`).

## Build and usage

Build standalone from this directory or via the top-level `Makefile`:

```sh
# Standalone build
yacc -d es51.y && lex js.l && cc -std=c99 -D_POSIX_C_SOURCE=200809L -O2 \
  -o parser lex.yy.c y.tab.c ast.c js_shim.c

# Or from repository root
make javascript
```

Run the parser on a file or standard input:

```sh
./parser examples/event_emitter.js          # quiet validation (exit 0/1)
./parser --ast examples/functional_utils.js # print ASCII AST
./parser --dot examples/regex_tokenizer.js | dot -Tsvg -o ast.svg
./parser --tokens examples/event_emitter.js # dump post-ASI tokens
./parser < tests/megatest.js                # read from stdin
```

## Grammar highlights for study

- **0 shift/reduce, 0 reduce/reduce conflicts**: All expression precedence is
  stratified in `es51.y`. The sole precedence directive is
  `%nonassoc LOWER_THAN_ELSE` / `TOK_ELSE` for dangling `else` (ES5.1 §12.5).
- **`ExpressionStatement` lookahead restriction (ES5.1 §12.4)**: `expr_no_bf`
  forbids leading `{` and `function` so `block`, `object_literal`,
  `function_declaration`, and `function_expression` parse unambiguously with
  zero conflicts.
- **`ExpressionNoIn` (ES5.1 §11.14 / §12.6.3)**: Parallel `*_no_in` rules
  disambiguate `for (k in obj)` from `for (i = 0; ...)` without backtracking.
- **ASI and lexical goal shim (`js_shim.c`, ES5.1 §7 & §7.9)**: A unified
  delimiter stack distinguishes statement headers (`if (...)`), expression
  parentheses, statement blocks, function declarations, and object literals.
  It enforces `[no LineTerminator here]` restricted productions (`throw`,
  `return`, `break`, `continue`, postfix `++`/`--`) and switches between
  `GOAL_DIV` and `GOAL_REGEXP` for `/` and `/=`.
- **Non-strict ES5.1 scope**: Strict-mode contextual checks (`"use strict"`
  future reserved words, `with` ban, duplicate parameters) are semantic
  checks outside the context-free grammar.

## Examples and tests

- `examples/event_emitter.js` — prototypes, closures, getters/setters,
  `try`/`catch`/`finally`, multi-line expressions.
- `examples/regex_tokenizer.js` — regex vs. division disambiguation, ASI,
  `switch`, labeled loops.
- `examples/functional_utils.js` — higher-order functions, IIFEs, `for-in`,
  `IdentifierName` keyword properties.
- `tests/` — `megatest.js`, `positive/`, `negative/`, and golden `ast/` trees.

## References

- ECMA-262, 5.1 Edition (June 2011), §7 (Lexical Conventions), §11–§14,
  and Annex A (Grammar Summary).
