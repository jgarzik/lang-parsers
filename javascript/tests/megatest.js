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
0XFF;           // uppercase X
0XDEADBEEF;     // uppercase X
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
// Additional escape sequences
"\0";           // NUL
"\b";           // backspace
"\f";           // form feed
"\v";           // vertical tab
"\r";           // carriage return
"\0\b\f\v\r\n\t";  // all escapes combined

// Regular expressions
/simple/;
/with flags/gi;
/with\/escape/;
/[charclass]/;
/[^negated]/;
/nested[[\]]/;
/escaped\//;
// All flag combinations
/a/g;
/a/i;
/a/m;
/a/gi;
/a/gm;
/a/im;
/a/gim;
/a/mig;         // order doesn't matter
// More regex patterns
/^$/;           // anchors
/a+/;           // one or more
/a*/;           // zero or more
/a?/;           // optional
/a+?/;          // non-greedy
/a{3}/;         // exact count
/a{1,3}/;       // range
/\d\w\s/;       // character class escapes
/\D\W\S/;       // negated class escapes
/[\b]/;         // backspace in char class
/[a-z]/;        // range
/[^a-z]/;       // negated range
/(?:a)/;        // non-capturing group
/(a)/;          // capturing group
/(a)\1/;        // backreference
/a|b/;          // alternation
/a|b|c/;        // multiple alternation
/./;            // any char
/\./;           // escaped dot
/$/;            // end anchor
/^/;            // start anchor
/\b/;           // word boundary
/\B/;           // non-word boundary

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

// Duplicate keys (valid syntax)
({a: 1, a: 2});
({a: 1, b: 2, a: 3});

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
// Complex new expressions
new new Foo;
new new Foo();
new Foo().bar;
new Foo().bar();
new Foo()[0];
new (Foo.Bar)();
new Foo.Bar();
new Foo.Bar.Baz();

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
// COMPLEX EXPRESSIONS
// ============================================================

// Deeply nested parentheses
((((a))));
(((1 + 2)));
((a + b) * (c + d));

// Deep member/subscript chains
a.b.c.d.e.f;
a[0][1][2][3];
a.b[0].c[1].d;

// Deep call chains
a()()()();
a.b().c().d();
a()[0]().b;

// Nested ternaries
a ? b : c ? d : e;
a ? b ? c : d : e;
a ? b ? c : d : e ? f : g;

// Complex combined expressions
a.b().c[0].d();
new Foo().bar().baz;
(a || b) && (c || d);
a ? b.c : d.e;

// ============================================================
// BLOCK STATEMENT
// ============================================================

{ }
{ a; }
{ a; b; c; }
{ var x = 1; x++; }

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
// for-in with complex LHS
for (a.b in c) d;
for (a[0] in c) d;
for (a.b.c in d) e;
for (a[0][1] in b) c;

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
// Empty bodies
try { } catch (e) { }
try { } finally { }
try { } catch (e) { } finally { }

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
// Function expressions in various contexts
(function f() {})();
[function() {}];
[function f() {}];
({a: function() {}});
({a: function f() {}});
(function() { function inner() {} })();
1, function() {};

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
// More regex contexts
for (;;) /a/;
do /a/; while (0);
1, /a/;
void /a/;
delete /a/;
x * /a/;
x % /a/;
x < /a/;
x > /a/;
x & /a/;
x | /a/;
x ^ /a/;
x && /a/;
x || /a/;
x ? /a/ : /b/;
new /a/;
x << /a/;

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
