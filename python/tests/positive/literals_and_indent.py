# Numeric underscores, 0o/0b/0x, complex, triple-quotes, Unicode IDs, no EOF NL
big = 1_000_000
perm = 0o755
bits = 0b1010_0101
flt = 1_000.000_001
imag = 3.5j
q4 = """ends with escaped quote\""""
q5 = """contains "one" and ""two"" quotes"""
raw = r"escaped \" quote"
café = big + perm + bits
continued = 1 + \
    2
if café > 0: x = 1; y = 2