type Pair[T] = tuple[T, T]

def unwrap[T](x: T) -> T:
    match x:
        case [a, *rest] if a > 0:
            return f"{a=!r}"
        case _:
            return x

try:
    pass
except* ValueError as eg:
    pass
