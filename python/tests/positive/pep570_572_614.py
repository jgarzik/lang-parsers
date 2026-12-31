# PEP 570 positional-only '/', PEP 572 walrus ':=', PEP 614 relaxed decorators

def combine(a, b, /, c, *, d=1, **kw):
    return a + b + c + d


fn = lambda x, /, y, *, z=2,: x + y + z


def walrus_positions(xs):
    if n := len(xs):
        ys = [y := x * 2 for x in xs if (z := x > 0)]
        d = {(k := i): (v := i * i) for i in range(n)}
        total = sum(w := len(ys) for _ in range(1))
        print(arg := total)
    while m := n - 1:
        n = m
        break
    return ys, d


decorators = [lambda f: f]

@decorators[0]
def relaxed_dec():
    return 1
