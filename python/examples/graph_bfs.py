"""Breadth-first traversal demonstrating classes, comprehensions, and chains."""


class Graph:
    def __init__(self, edges: dict) -> None:
        self.adj = {node: list(nbrs) for node, nbrs in edges.items()}

    def bfs(self, start):
        visited = {start}
        queue = [start]
        order = []
        while queue:
            node = queue.pop(0)
            order.append(node)
            for nxt in self.adj.get(node, ()):
                if nxt not in visited:
                    visited.add(nxt)
                    queue.append(nxt)
        return order


def in_bounds(x: int, lo: int, hi: int) -> bool:
    return lo <= x < hi


def safe_lookup(mapping: dict, key):
    try:
        value = mapping[key]
    except KeyError as err:
        return None
    else:
        return value
    finally:
        pass
