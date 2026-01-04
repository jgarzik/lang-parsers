# Python 3.9 Comprehensive Parser Test
# This file tests all major grammar elements organized by category

# ============================================================================
# SECTION 1: LITERALS
# ============================================================================

# Integer literals
x = 0
x = 42
x = 1_000_000
x = 0x1A2B
x = 0X1a2b
x = 0o755
x = 0O777
x = 0b1010
x = 0B1111
x = 0x_1_2_3
x = 0o_7_5_5
x = 0b_1_0_1_0

# Float literals
x = 3.14
x = .5
x = 5.
x = 3.14e10
x = 3.14E-10
x = 1e100
x = 1_000.000_001
x = 1.5e-5

# Imaginary literals
x = 1j
x = 1J
x = 3.14j
x = 1e10j

# Boolean and None literals
x = True
x = False
x = None

# Ellipsis
x = ...

# String literals - single and double quotes
x = 'single'
x = "double"
x = 'with "quotes" inside'
x = "with 'quotes' inside"

# String literals - triple quoted
x = '''triple single'''
x = """triple double"""
x = '''multi
line
string'''
x = """another
multi
line"""

# String literals - escape sequences
x = "tab\there"
x = "newline\nhere"
x = 'escape\\backslash'

# String literals - prefixes
x = f"formatted {1+1}"
x = F"formatted upper"
x = r"raw\nstring"
x = R"raw\tupper"
x = b"bytes"
x = B"bytes upper"
x = u"unicode"
x = U"unicode upper"

# String literals - combined prefixes
x = fr"raw formatted {1}"
x = rf"raw formatted {2}"
x = FR"raw formatted {3}"
x = RF"raw formatted {4}"
x = br"raw bytes"
x = rb"raw bytes"
x = BR"raw bytes"
x = RB"raw bytes"

# String concatenation
x = "hello" "world"
x = "a" "b" "c"

# ============================================================================
# SECTION 2: BINARY OPERATORS
# ============================================================================

# Arithmetic operators
x = 1 + 2
x = 5 - 3
x = 4 * 5
x = 10 / 3
x = 10 // 3
x = 10 % 3
x = 2 ** 8
x = matrix @ vector

# Chained arithmetic
x = 1 + 2 + 3
x = 1 - 2 - 3
x = 2 * 3 * 4
x = 2 ** 3 ** 2

# Bitwise operators
x = 0xFF | 0x0F
x = 0xFF ^ 0x0F
x = 0xFF & 0x0F
x = 1 << 4
x = 16 >> 2

# Comparison operators
x = 1 < 2
x = 2 > 1
x = 1 == 1
x = 1 != 2
x = 1 <= 2
x = 2 >= 1

# Chained comparisons
x = 1 < 2 < 3
x = 1 < 2 <= 3
x = a == b == c

# Membership operators
x = 1 in [1, 2, 3]
x = 4 not in [1, 2, 3]

# Identity operators
x = a is b
x = a is not b
x = a is None
x = a is not None

# Boolean operators
x = True and False
x = True or False
x = a and b and c
x = a or b or c
x = a and b or c
x = (a or b) and c

# ============================================================================
# SECTION 3: UNARY OPERATORS
# ============================================================================

x = +5
x = -5
x = ~0xFF
x = not True
x = not False
x = not not True
x = --5
x = +-5
x = ~-1

# ============================================================================
# SECTION 4: ASSIGNMENT OPERATORS
# ============================================================================

# Simple assignment
x = 1
x = y = z = 1

# Augmented assignment
x += 1
x -= 1
x *= 2
x /= 2
x //= 2
x %= 3
x **= 2
x @= matrix
x &= 0xFF
x |= 0x0F
x ^= 0xF0
x <<= 2
x >>= 2

# Tuple unpacking
a, b = 1, 2
a, b, c = 1, 2, 3
(a, b) = (1, 2)

# Starred unpacking
a, *b = [1, 2, 3, 4]
*a, b = [1, 2, 3, 4]
a, *b, c = [1, 2, 3, 4, 5]

# Walrus operator
if (n := len("hello")) > 3:
    x = n

# Type annotations
x: int
x: int = 5
x: list[int] = []
obj.attr: str = "value"

# ============================================================================
# SECTION 5: DATA STRUCTURES
# ============================================================================

# Lists
x = []
x = [1]
x = [1, 2, 3]
x = [1, 2, 3,]
x = [[1, 2], [3, 4]]
x = [1, "two", 3.0, None]

# Tuples
x = ()
x = (1,)
x = (1, 2)
x = (1, 2, 3)
x = 1, 2, 3
x = ((1, 2), (3, 4))

# Dictionaries
x = {}
x = {1: 2}
x = {"a": 1, "b": 2}
x = {1: 2, 3: 4,}
x = {"nested": {"key": "value"}}

# Sets
x = {1}
x = {1, 2, 3}
x = {1, 2, 3,}
x = {"a", "b", "c"}

# Dict with star unpacking
x = {**d1, **d2}
x = {"a": 1, **other}

# ============================================================================
# SECTION 6: COMPREHENSIONS
# ============================================================================

# List comprehensions
x = [i for i in range(10)]
x = [i * 2 for i in range(10)]
x = [i for i in range(10) if i % 2 == 0]
x = [i for i in range(10) if i > 3 if i < 8]
x = [x + y for x in [1, 2] for y in [3, 4]]
x = [[j for j in range(3)] for i in range(3)]

# Dict comprehensions
x = {k: v for k, v in items}
x = {k: v for k, v in items if v > 0}
x = {i: i**2 for i in range(5)}

# Set comprehensions
x = {i for i in range(10)}
x = {i * 2 for i in range(10) if i % 2 == 0}

# Generator expressions
x = (i for i in range(10))
x = (i * 2 for i in range(10))
x = (i for i in range(10) if i % 2 == 0)

# ============================================================================
# SECTION 7: SUBSCRIPT AND SLICING
# ============================================================================

# Simple indexing
x = a[0]
x = a[-1]
x = a[i]

# Slicing
x = a[1:2]
x = a[1:]
x = a[:2]
x = a[:]
x = a[::2]
x = a[1::2]
x = a[:5:2]
x = a[1:5:2]
x = a[::-1]

# Multi-dimensional indexing
x = a[0, 1]
x = a[0, 1, 2]
x = a[:, 0]
x = a[0, :]
x = a[1:3, 2:4]

# Nested subscript
x = a[b[0]]
x = a[0][1][2]

# ============================================================================
# SECTION 8: FUNCTION CALLS
# ============================================================================

# Simple calls
f()
print()

# Positional arguments
f(1)
f(1, 2)
f(1, 2, 3)

# Keyword arguments
f(a=1)
f(a=1, b=2)
f(x=1, y=2, z=3)

# Mixed arguments
f(1, a=2)
f(1, 2, a=3, b=4)

# Star expansion
f(*args)
f(**kwargs)
f(*args, **kwargs)
f(1, *args)
f(1, *args, **kwargs)
f(1, *args, a=2, **kwargs)

# Trailing comma
f(1,)
f(1, 2,)
f(a=1,)

# Method calls
obj.method()
obj.method(1, 2)
obj.attr.method()

# Chained calls
f()()
f(1)(2)(3)
obj.method().other()

# ============================================================================
# SECTION 9: CONTROL FLOW
# ============================================================================

# If statements
if True:
    pass

if a:
    x = 1
else:
    x = 2

if a:
    x = 1
elif b:
    x = 2

if a:
    x = 1
elif b:
    x = 2
elif c:
    x = 3
else:
    x = 4

# While loops
while True:
    pass

while condition:
    x += 1

while condition:
    x += 1
else:
    y = 0

# For loops
for i in range(10):
    pass

for i in items:
    process(i)

for i, j in pairs:
    process(i, j)

for i in range(10):
    process(i)
else:
    done()

for *a, b in items:
    pass

# Try/except/finally
try:
    x = 1
except:
    pass

try:
    x = 1
except Exception:
    pass

try:
    x = 1
except Exception as e:
    handle(e)

try:
    x = 1
except TypeError:
    pass
except ValueError:
    pass

try:
    x = 1
except Exception:
    pass
else:
    success()

try:
    x = 1
finally:
    cleanup()

try:
    x = 1
except Exception:
    handle()
finally:
    cleanup()

try:
    x = 1
except Exception:
    handle()
else:
    success()
finally:
    cleanup()

# With statements
with open("file"):
    pass

with open("file") as f:
    data = f.read()

with open("a") as a, open("b") as b:
    pass

with ctx1, ctx2, ctx3:
    pass

with ctx1 as a, ctx2 as b:
    pass

# ============================================================================
# SECTION 10: FUNCTION DEFINITIONS
# ============================================================================

# Simple functions
def simple():
    pass

def with_body():
    x = 1
    return x

# Parameters
def positional(a, b, c):
    pass

def with_defaults(a, b=1, c=2):
    pass

def star_args(*args):
    pass

def kwargs_only(**kwargs):
    pass

def mixed(a, b, *args, **kwargs):
    pass

def keyword_only(a, *, b, c):
    pass

def keyword_only_with_default(a, *, b=1, c=2):
    pass

def pos_only(a, b, /, c, d):
    pass

# Type annotations
def annotated(x: int) -> int:
    return x

def annotated_default(x: int = 0) -> int:
    return x

def complex_annotations(x: list[int], y: dict[str, int]) -> tuple[int, str]:
    return (1, "a")

def star_annotated(*args: int, **kwargs: str) -> None:
    pass

# Decorators
@decorator
def decorated():
    pass

@decorator(arg)
def decorated_with_arg():
    pass

@decorator1
@decorator2
@decorator3
def multi_decorated():
    pass

@module.decorator
def dotted_decorator():
    pass

# Nested functions
def outer():
    def inner():
        pass
    return inner

# ============================================================================
# SECTION 11: CLASS DEFINITIONS
# ============================================================================

# Simple class
class Empty:
    pass

class WithBody:
    x = 1

# Inheritance
class Child(Parent):
    pass

class Multiple(A, B, C):
    pass

class WithKeyword(Base, metaclass=Meta):
    pass

# Methods
class WithMethods:
    def method(self):
        pass

    def method_args(self, a, b):
        pass

    @classmethod
    def class_method(cls):
        pass

    @staticmethod
    def static_method():
        pass

# Properties and decorators
class WithProperties:
    @property
    def value(self):
        return self._value

    @value.setter
    def value(self, v):
        self._value = v

# Class with init
class WithInit:
    def __init__(self, value):
        self.value = value

# Decorated class
@decorator
class DecoratedClass:
    pass

@decorator1
@decorator2
class MultiDecorated:
    pass

# ============================================================================
# SECTION 12: LAMBDA EXPRESSIONS
# ============================================================================

x = lambda: 1
x = lambda: None
x = lambda x: x
x = lambda x: x + 1
x = lambda x, y: x + y
x = lambda x, y, z: x + y + z
x = lambda x=1: x
x = lambda x, y=1: x + y
x = lambda *args: args
x = lambda **kwargs: kwargs
x = lambda *args, **kwargs: (args, kwargs)
x = lambda x, *args, **kwargs: x

# Lambda in expressions
x = (lambda x: x)(5)
x = list(map(lambda x: x * 2, items))
x = sorted(items, key=lambda x: x.value)

# ============================================================================
# SECTION 13: CONDITIONAL EXPRESSIONS
# ============================================================================

x = a if condition else b
x = 1 if True else 0
x = "yes" if flag else "no"
x = a if a else b if b else c
x = (a if x else b) if y else c

# In various contexts
x = [a if condition else b for item in items]
f(a if condition else b)

# ============================================================================
# SECTION 14: IMPORT STATEMENTS
# ============================================================================

import os
import sys
import os, sys
import os.path
import collections.abc

import os as operating_system
import sys as system
import os as o, sys as s

from os import path
from os import path, name
from os import (path, name)
from os import path as p
from os import path as p, name as n

from os import *

from . import module
from .. import module
from ... import module
from .submodule import thing
from ..parent import thing

# ============================================================================
# SECTION 15: SPECIAL STATEMENTS
# ============================================================================

# Pass, break, continue
def uses_pass():
    pass

def uses_break():
    while True:
        break

def uses_continue():
    for i in range(10):
        continue

# Return
def return_none():
    return

def return_value():
    return 42

def return_multiple():
    return 1, 2, 3

def return_expr():
    return a + b

# Raise
def raise_bare():
    raise

def raise_exception():
    raise Exception

def raise_with_arg():
    raise ValueError("message")

def raise_from():
    raise ValueError("new") from original

# Del
del x
del x, y
del x, y, z
del obj.attr
del a[0]

# Global and nonlocal
def uses_global():
    global x
    global x, y, z
    x = 1

def outer_nonlocal():
    x = 1
    def inner():
        nonlocal x
        x = 2
    return inner

# Assert
assert True
assert x > 0
assert x > 0, "x must be positive"
assert condition, f"failed: {value}"

# Yield
def generator():
    yield 1
    yield 2
    yield 3

def yield_expr():
    x = yield
    y = yield 1

def yield_from_gen():
    yield from other_gen()
    yield from range(10)
    yield from [1, 2, 3]

# ============================================================================
# SECTION 16: ASYNC/AWAIT
# ============================================================================

async def async_simple():
    pass

async def async_with_await():
    await coroutine()

async def async_with_return():
    result = await coroutine()
    return result

async def async_for_loop():
    async for item in aiter:
        process(item)

async def async_with_stmt():
    async with context() as ctx:
        await ctx.operation()

async def async_comprehension():
    return [x async for x in aiter]

# Decorated async
@decorator
async def decorated_async():
    await something()

# ============================================================================
# SECTION 17: EDGE CASES AND COMPLEX EXPRESSIONS
# ============================================================================

# Nested data structures
x = {"a": [1, 2, {"b": (3, 4)}]}
x = [[i + j for j in range(3)] for i in range(3)]

# Complex expressions
x = (a + b) * (c - d) / (e ** f)
x = a and b or c and d
x = not (a and b) or (c and not d)

# Multiple statements on one line (semicolons)
a = 1; b = 2; c = 3

# Parenthesized expressions
x = (1 + 2)
x = ((1 + 2) * 3)
x = (
    1 +
    2 +
    3
)

# Long function calls with line continuation
result = some_function(
    arg1,
    arg2,
    kwarg1=value1,
    kwarg2=value2,
)

# Attribute chains
x = obj.attr1.attr2.attr3
x = obj.method1().method2().attr

# Complex slicing
x = matrix[1:3, 2:4]
x = tensor[..., 0]
x = array[None, :, None]

# F-string expressions
x = f"{value}"
x = f"{value!r}"
x = f"{value:>10}"
x = f"{value:.2f}"
x = f"Result: {a + b}"
x = f"Nested: {d['key']}"

# Walrus in various contexts
if (match := pattern.search(text)) is not None:
    process(match)

while (line := file.readline()):
    process(line)

[y for x in data if (y := f(x)) is not None]

# Print statement (function call)
print("Hello, World!")
print(1, 2, 3, sep=", ")
print("end", end="")

# ============================================================================
# END OF TEST FILE
# ============================================================================
