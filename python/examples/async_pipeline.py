"""Async pipeline demonstrating async/await and PEP 614 relaxed decorators."""


def registry():
    return [lambda fn: fn]


@(hooks := registry())[0]
async def fetch_all(client, urls):
    results = []
    async with client.session() as sess:
        async for url in urls:
            data = await sess.get(url)
            results.append(data)
    return results


async def collect_even(stream):
    return [item async for item in stream if item % 2 == 0]
