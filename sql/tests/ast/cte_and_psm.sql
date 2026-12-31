WITH RECURSIVE tree (id) AS (
    SELECT id FROM nodes WHERE parent_id IS NULL
    UNION ALL
    SELECT n.id FROM nodes n INNER JOIN tree t ON n.parent_id = t.id
)
SEARCH DEPTH FIRST BY id SET seq
CYCLE id SET is_cyc TO 1 DEFAULT 0 USING path
SELECT id, seq FROM tree;

CREATE PROCEDURE hr.bump(IN emp_id INTEGER)
BEGIN
    DECLARE bonus INTEGER DEFAULT 100;
    SET bonus = bonus + 50;
END;
