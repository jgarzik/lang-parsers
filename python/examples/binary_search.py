"""Binary search demonstrating Python 3.9 type hints, PEP 570 '/', and ':='."""


def binary_search(items: list, target: int, /, *, lo: int = 0) -> int:
    hi: int = len(items) - 1
    while lo <= hi:
        mid = (lo + hi) // 2
        if (val := items[mid]) == target:
            return mid
        elif val < target:
            lo = mid + 1
        else:
            hi = mid - 1
    return -1


def first_and_last(seq: list) -> tuple:
    head = seq[:1:]
    tail = seq[-1::]
    return (head, tail)
