// JavaScript ES5.1 Megatest
// Tests all ES5.1 syntax features for the parser

// ============================================================
// LITERALS
// ============================================================

// Null and boolean
null;
true;
false;

// Numbers
0;
123;
123.456;
.456;
123.;
1e10;
1e+10;
1e-10;
1.5e10;
0xDEADBEEF;
0x123abc;
// Octal literals (legacy, non-strict mode)
0777;
01234567;

// Strings
"hello";
'world';
"with \"escape\"";
// Octal escapes in strings (legacy)
"\101\102\103";  // "ABC"
'with \'escape\'';
"line\ncontinuation";
"tab\there";
"\x41";
"\u0041";
"line \
continuation";

// Regular expressions
/simple/;
/with flags/gi;
/with\/escape/;
/[charclass]/;
/[^negated]/;
/nested[[\]]/;
/escaped\//;

// ============================================================
// IDENTIFIERS AND THIS
// ============================================================

foo;
_bar;
$baz;
abc123;
this;

// Unicode escape sequences in identifiers (ES5.1)
\u0066oo;        // "foo" - escape at start
f\u006fo;        // "foo" - escape in middle
fo\u006f;        // "foo" - escape at end
\u0024price;     // "$price" - $ via escape
\u005fval;       // "_val" - _ via escape

// ============================================================
// ARRAY LITERALS
// ============================================================

[];
[1];
[1, 2, 3];
[1, , 3];  // elision
[, , ,];   // elisions only
[1, 2,];   // trailing comma

// ============================================================
// OBJECT LITERALS
// ============================================================

({});
({a: 1});
({a: 1, b: 2});
({"string key": 3});
({123: 4});
({a: 1,});  // trailing comma

// Getters and setters
({
    get x() { return this._x; },
    set x(v) { this._x = v; }
});

// ============================================================
// PRIMARY EXPRESSIONS
// ============================================================

this;
null;
true;
false;
42;
"string";
/regexp/;
[1, 2, 3];
({key: "value"});
(1 + 2);

// ============================================================
// MEMBER EXPRESSIONS
// ============================================================

a.b;
a.b.c;
a[0];
a[b];
a["key"];
a.b[c].d;
new Foo;
new Foo();
new Foo(1, 2);
new a.b.c();

// ============================================================
// CALL EXPRESSIONS
// ============================================================

foo();
foo(1);
foo(1, 2, 3);
foo()();
foo().bar;
foo()[0];
foo.bar();
foo.bar.baz();

// ============================================================
// POSTFIX EXPRESSIONS
// ============================================================

a++;
a--;
a.b++;
a[0]--;

// ============================================================
// UNARY EXPRESSIONS
// ============================================================

delete a;
delete a.b;
void 0;
void a;
typeof a;
typeof "string";
++a;
--a;
+a;
-a;
~a;
!a;
!!a;

// ============================================================
// BINARY EXPRESSIONS - MULTIPLICATIVE
// ============================================================

a * b;
a / b;
a % b;
a * b / c % d;

// ============================================================
// BINARY EXPRESSIONS - ADDITIVE
// ============================================================

a + b;
a - b;
a + b - c;

// ============================================================
// BINARY EXPRESSIONS - SHIFT
// ============================================================

a << b;
a >> b;
a >>> b;

// ============================================================
// BINARY EXPRESSIONS - RELATIONAL
// ============================================================

a < b;
a > b;
a <= b;
a >= b;
a instanceof b;
a in b;

// ============================================================
// BINARY EXPRESSIONS - EQUALITY
// ============================================================

a == b;
a != b;
a === b;
a !== b;

// ============================================================
// BINARY EXPRESSIONS - BITWISE
// ============================================================

a & b;
a | b;
a ^ b;
a & b | c ^ d;

// ============================================================
// BINARY EXPRESSIONS - LOGICAL
// ============================================================

a && b;
a || b;
a && b || c;
a || b && c;

// ============================================================
// CONDITIONAL EXPRESSION
// ============================================================

a ? b : c;
a ? b ? c : d : e;
a || b ? c : d;

// ============================================================
// ASSIGNMENT EXPRESSIONS
// ============================================================

a = b;
a += b;
a -= b;
a *= b;
a /= b;
a %= b;
a <<= b;
a >>= b;
a >>>= b;
a &= b;
a |= b;
a ^= b;
a.b = c;
a[0] = b;

// ============================================================
// COMMA EXPRESSION
// ============================================================

a, b;
a, b, c;
(a, b, c);

// ============================================================
// OPERATOR PRECEDENCE
// ============================================================

a + b * c;
(a + b) * c;
a || b && c;
a ? b : c = d;
a = b = c;

// ============================================================
// VAR STATEMENT
// ============================================================

var x;
var x, y, z;
var x = 1;
var x = 1, y = 2;
var x = 1, y, z = 3;

// ============================================================
// EMPTY STATEMENT
// ============================================================

;
;;

// ============================================================
// EXPRESSION STATEMENT
// ============================================================

1 + 2;
foo();
a = b;

// ============================================================
// IF STATEMENT
// ============================================================

if (true) x;
if (true) x; else y;
if (a) if (b) c; else d;
if (a) { x; } else { y; }

// ============================================================
// ITERATION STATEMENTS
// ============================================================

// do-while
do x; while (y);
do { x; } while (y);

// while
while (x) y;
while (x) { y; }

// for
for (;;) break;
for (i = 0;;) break;
for (; i < 10;) break;
for (;; i++) break;
for (i = 0; i < 10; i++) x;
for (var i = 0; i < 10; i++) x;
for (var i = 0, j = 10; i < j; i++, j--) x;

// for-in
for (x in y) z;
for (var x in y) z;

// ============================================================
// CONTINUE AND BREAK
// ============================================================

while (true) { continue; }
while (true) { break; }
outer: while (true) { continue outer; }
outer: while (true) { break outer; }

// ============================================================
// RETURN STATEMENT
// ============================================================

function f() { return; }
function g() { return 42; }
function h() { return a + b; }

// ============================================================
// WITH STATEMENT
// ============================================================

with (obj) { x; }
with (obj) x;

// ============================================================
// SWITCH STATEMENT
// ============================================================

switch (x) {}
switch (x) { case 1: break; }
switch (x) { case 1: case 2: break; }
switch (x) { default: break; }
switch (x) { case 1: break; default: break; case 2: break; }
switch (x) {
    case 1:
        a;
        break;
    case 2:
        b;
        break;
    default:
        c;
}

// ============================================================
// LABELLED STATEMENT
// ============================================================

label: x;
outer: inner: x;
loop: while (true) break loop;

// ============================================================
// THROW STATEMENT
// ============================================================

function throwTest() {
    throw new Error("message");
}

// ============================================================
// TRY STATEMENT
// ============================================================

try { x; } catch (e) { y; }
try { x; } finally { z; }
try { x; } catch (e) { y; } finally { z; }
try {
    throw new Error();
} catch (e) {
    handleError(e);
} finally {
    cleanup();
}

// ============================================================
// DEBUGGER STATEMENT
// ============================================================

debugger;

// ============================================================
// FUNCTION DECLARATION
// ============================================================

function empty() {}
function one(a) { return a; }
function two(a, b) { return a + b; }
function nested() {
    function inner() {}
    return inner;
}

// ============================================================
// FUNCTION EXPRESSION
// ============================================================

var f = function() {};
var g = function named() {};
var h = function(a, b) { return a + b; };
(function() {})();
(function(x) { return x; })(42);

// ============================================================
// STRICT MODE DIRECTIVE
// ============================================================

// Function with strict mode directive
function strictFunc() {
    "use strict";
    return this;
}

// Function with single-quote directive
function strictFunc2() {
    'use strict';
    return 42;
}

// IIFE with strict mode
(function() {
    "use strict";
    var x = 1;
})();

// ============================================================
// REGEX VS DIVISION DISAMBIGUATION
// ============================================================

// Division
a / b;
a / b / c;
x = a / b;
(a) / b;
a[0] / b;

// Regex after keywords/operators
if (x) /a/.test(y);
while (x) /a/.test(y);
return /a/;
throw /a/;
switch(x) { case /a/: break; }
x = /a/;
x + /a/;
x - /a/;
[/a/];
({a: /b/});
(/a/);
!/a/.test(x);
typeof /a/;

// ============================================================
// ASI (AUTOMATIC SEMICOLON INSERTION)
// ============================================================

// After statement-ending tokens across newlines
var asi_x = 1
var asi_y = 2

// Before closing brace
{ var asi_z = 1 }

// Multiple statements without semicolons
var asi_a = 1
var asi_b = 2
var asi_c = 3

// ASI with function
function asi_func() {
    return 42
}

// ASI doesn't apply inside object literals
var asi_obj = {a: 1, b: 2}

// At EOF (no semicolon needed)
var last = "test"
