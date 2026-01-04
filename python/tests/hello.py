# Test Python 3.9 syntax parsing

def hello(name: str) -> str:
    """Return a greeting message."""
    return f"Hello, {name}!"

class Greeter:
    def __init__(self, default_name: str = "World"):
        self.default_name = default_name

    def greet(self, name: str = None) -> str:
        if name is None:
            name = self.default_name
        return hello(name)

# Test walrus operator (Python 3.8+)
if (n := len("hello")) > 3:
    x = n * 2

# Test list comprehension
squares = [x**2 for x in range(10)]

# Test dictionary comprehension
word_lengths = {word: len(word) for word in ["hello", "world"]}

# Test async/await syntax
async def async_example():
    await some_coroutine()

# Test try/except/finally
try:
    result = 1 / 0
except ZeroDivisionError as e:
    result = 0
finally:
    pass

# Test with statement
with open("file.txt") as f:
    data = f.read()

# Test lambda
add = lambda x, y: x + y

# Test *args and **kwargs
def variadic(*args, **kwargs):
    return args, kwargs

print(hello("World"))
