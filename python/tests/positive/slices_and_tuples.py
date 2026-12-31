# All slice forms, 1-element tuples, yield in augassign/annassign

def slices_and_generators(a):
    s1 = a[1:2:]
    s2 = a[:2:]
    s3 = a[1::]
    s4 = a[::]
    s5 = a[:]
    single = (1,)
    bare_single = 1,
    pair: tuple = 1, 2
    got: int = yield 1
    got += yield 2
    total = sum(x * x for x in range(5))
    return single, bare_single, pair, got, total, s1, s2, s3, s4, s5
