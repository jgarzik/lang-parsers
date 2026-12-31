async def f(xs):
    @dec
    async for x in xs:
        pass
