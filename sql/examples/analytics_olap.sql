-- analytics_olap.sql - SQL:1999 OLAP window functions and grouping sets
--
-- Demonstrates ISO/IEC 9075:1999 analytical queries:
--   - Named WINDOW clauses and frame bounds (ROWS / RANGE / GROUPS)
--   - Ranking and value window functions (RANK, DENSE_RANK, LAG, LEAD)
--   - Aggregate FILTER clauses and GROUP BY ROLLUP / CUBE / GROUPING SETS
--   - Set-operation precedence (INTERSECT binds tighter than UNION/EXCEPT)

CREATE TABLE sales_orders (
    order_id    INTEGER PRIMARY KEY,
    region      VARCHAR(32) NOT NULL,
    category    VARCHAR(32) NOT NULL,
    order_date  DATE NOT NULL,
    amount      DECIMAL(12, 2) NOT NULL CHECK (amount >= 0)
);

-- Moving 7-row revenue average and period-over-period delta by region
SELECT
    region,
    order_date,
    amount,
    SUM(amount) OVER region_win AS running_total,
    AVG(amount) OVER (
        PARTITION BY region
        ORDER BY order_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS moving_avg_7,
    RANK() OVER (
        PARTITION BY region
        ORDER BY amount DESC NULLS LAST
    ) AS order_rank,
    LAG(amount, 1, 0) OVER region_win AS prev_amount,
    COUNT(DISTINCT category) FILTER (WHERE amount > 100) OVER (
        PARTITION BY region
    ) AS high_value_categories
FROM sales_orders
WHERE order_date >= DATE '2025-01-01'
WINDOW region_win AS (
    PARTITION BY region
    ORDER BY order_date ASC
    ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
)
ORDER BY region, order_date;

-- Multi-dimensional revenue summary with ROLLUP and GROUPING()
SELECT
    region,
    category,
    GROUPING(region) AS is_region_subtotal,
    COUNT(*) AS order_count,
    COUNT(DISTINCT order_date) AS active_days,
    SUM(amount) AS total_revenue
FROM sales_orders
GROUP BY ROLLUP (region, category)
HAVING SUM(amount) > 0
ORDER BY region NULLS LAST, category NULLS LAST;

-- Grouping sets combining regional and categorical totals
SELECT region, category, SUM(amount) AS revenue
FROM sales_orders
GROUP BY GROUPING SETS ((region), (category), ());

-- Set operations: INTERSECT binds more tightly than UNION
SELECT region FROM sales_orders WHERE category = 'Hardware'
UNION
SELECT region FROM sales_orders WHERE category = 'Software'
INTERSECT
SELECT region FROM sales_orders WHERE amount >= 500;
