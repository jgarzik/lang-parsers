-- recursive_bom.sql - Recursive CTEs (Bill of Materials) and collections
--
-- Demonstrates ISO/IEC 9075:1999 recursive queries and collection features:
--   - WITH RECURSIVE with SEARCH DEPTH FIRST and CYCLE detection
--   - LATERAL derived tables and correlated subqueries
--   - ARRAY constructors, subscripts, and UNNEST(...) WITH ORDINALITY

CREATE TABLE parts (
    part_id      INTEGER PRIMARY KEY,
    part_name    VARCHAR(64) NOT NULL,
    unit_cost    DECIMAL(10, 2) NOT NULL,
    tags         VARCHAR(32) ARRAY[16]
);

CREATE TABLE bom_edges (
    parent_id    INTEGER NOT NULL REFERENCES parts (part_id),
    child_id     INTEGER NOT NULL REFERENCES parts (part_id),
    quantity     INTEGER NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (parent_id, child_id)
);

-- Explode a multi-level assembly tree with depth-first order and cycle guard
WITH RECURSIVE bom_tree (part_id, child_id, qty, depth) AS (
    SELECT e.parent_id, e.child_id, e.quantity, 1
    FROM bom_edges AS e
    WHERE e.parent_id = 100
    UNION ALL
    SELECT b.part_id, e.child_id, b.qty * e.quantity, b.depth + 1
    FROM bom_tree AS b
    INNER JOIN bom_edges AS e
        ON e.parent_id = b.child_id
    WHERE b.depth < 10
)
SEARCH DEPTH FIRST BY child_id SET traversal_order
CYCLE child_id SET is_cycle TO 'Y' DEFAULT 'N' USING visited_path
SELECT
    t.traversal_order,
    p.part_name,
    t.qty,
    t.depth,
    t.is_cycle
FROM bom_tree AS t
INNER JOIN parts AS p
    ON p.part_id = t.child_id
ORDER BY t.traversal_order;

-- Unnest array tags with ordinal positions and filter via LATERAL
SELECT
    p.part_id,
    p.part_name,
    tag_row.tag_name,
    tag_row.tag_pos
FROM parts AS p,
     UNNEST(p.tags) WITH ORDINALITY AS tag_row (tag_name, tag_pos),
     LATERAL (
         SELECT COUNT(*) AS sub_count
         FROM bom_edges AS e
         WHERE e.parent_id = p.part_id
     ) AS children
WHERE p.tags[1] IS NOT NULL
ORDER BY p.part_id, tag_row.tag_pos;
