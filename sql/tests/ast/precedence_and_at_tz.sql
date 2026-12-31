SELECT t.addr.format(1)
FROM customers t
WHERE ts AT TIME ZONE 'UTC' AND flag
  AND name LIKE prefix || '%' ESCAPE '\';
