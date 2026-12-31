"""pattern_matching_312.py - Python 3.12 showcase example.

Demonstrates Python 3.10-3.12 syntax features:
  - PEP 634 structural pattern matching (match / case)
  - PEP 646 variadic generic subscripts (*Ts)
  - PEP 654 exception groups (except*)
  - PEP 695 type parameter syntax (type aliases, generic def / class)
  - PEP 701 formalized f-strings (reused quotes, nesting, format specs)
  - Python 3.10 parenthesized context managers
"""

from contextlib import nullcontext
from dataclasses import dataclass

type Point = tuple[float, float]
type Matrix[T] = list[list[T]]
type Callback[**P, R] = tuple[P, R]


@dataclass
class Circle:
    center: Point
    radius: float


@dataclass
class Rect:
    origin: Point
    width: float
    height: float


class Box[T]:
    def __init__(self, value: T) -> None:
        self.value = value

    def unwrap(self) -> T:
        return self.value


def first[T](items: list[T]) -> T | None:
    match items:
        case []:
            return None
        case [head, *_]:
            return head


def describe_shape(shape: object) -> str:
    match shape:
        case Circle(center=(0, 0), radius=r) if r > 0:
            return f"origin circle (r={r:.2f})"
        case Circle(center=(cx, cy), radius=r):
            return f"circle at ({cx}, {cy}) r={r}"
        case Rect(origin=(x, y), width=w, height=h) if w == h:
            return f"square at ({x}, {y}) side={w}"
        case {"kind": "polygon", "points": [first_pt, *rest], **extra}:
            label = f"polygon with {1 + len(rest)} vertices"
            return f"{label} ({extra["tag"] if "tag" in extra else "untagged"})"
        case int() | float() as num:
            return f"scalar {num=}"
        case _:
            return "unknown"


def handle_batch(tasks: list[int]) -> str:
    width = 6
    with (
        nullcontext("reader") as r,
        nullcontext("writer") as w,
    ):
        try:
            summary = f"{r}->{w}: {
                # PEP 701 allows comments and newlines inside f-string fields
                f"{len(tasks):>{width}}"
            }"
        except* ValueError as eg:
            return f"value errors: {eg!r}"
        except* KeyError as eg:
            return f"key errors: {eg!s}"
    return summary
