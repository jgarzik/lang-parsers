"""python312_features.py - Comprehensive Python 3.10-3.12 edge cases."""

from contextlib import nullcontext

# 1. Soft keywords (match, case, type) remain usable as ordinary identifiers
match = 10
case = 20
type = int
x = type(match + case)


def match_fn(match: int, case: int, type: str = "ok") -> tuple[int, str]:
    result = match + case
    return result, type


class Holder:
    def match(self, case):
        return self.type(case)

    def type(self, v):
        return v


# 2. PEP 695 type aliases and generic functions/classes
type Vector[T: (int, float)] = list[T]
type Variadic[*Ts] = tuple[*Ts]
type Handler[**P] = tuple[P]


def identity[T](value: T) -> T:
    return value


async def fetch_all[T, *Ts](first: T, *rest: *Ts) -> tuple[T, *Ts]:
    return (first, *rest)


class Pair[K, V]:
    def __init__(self, k: K, v: V) -> None:
        self.k = k
        self.v = v


# 3. PEP 634 structural pattern matching (all pattern forms + nested match)
class Color:
    RED = 1
    BLUE = 2


def classify(obj, inner):
    match obj:
        case None | True | False:
            return "singleton"
        case -1 | 0 | 1 + 2j | -3 - 4j:
            return "number"
        case Color.RED:
            return "red"
        case "a" "b":
            return "concat"
        case (a, *mid, b):
            case = a  # `case` inside a case body is an ordinary NAME
            match inner:
                case [1, 2]: return case
                case _: return b
        case {"k": [x, y], **rest} if x < y:
            return rest
        case Pair(1, v=val) as pair_obj:
            return (pair_obj, val)
        case _:
            return "fallback"


# 4. Python 3.10 parenthesized context managers (all variants)
with (nullcontext(1) as a, nullcontext(2) as b,):
    total = a + b

with (nullcontext(1), nullcontext(2) as b):
    total += b

with (nullcontext(1), nullcontext(2)):
    pass

with (nullcontext(1)) as single:
    total += single


# 5. PEP 654 except* exception groups
try:
    pass
except* (ValueError, TypeError) as eg:
    pass
except* KeyError:
    pass
else:
    pass
finally:
    pass


# 6. PEP 701 f-strings (reused quotes, nesting, escapes, dynamic specs, debug =)
data = {"key": "val"}
w = 8
p = 2
val = 3.14159
s1 = f"value={data["key"]}"
s2 = f"nested={f"{val:{w}.{p}f}"}"
s3 = f"braces={{ok}} {val=!r}"
s4 = rf"raw_bs=\{val}"
s5 = f"""multi
line {
    # comment inside f-string expression
    data["key"]
} end"""
s6 = "prefix " f"{val}" " suffix"
