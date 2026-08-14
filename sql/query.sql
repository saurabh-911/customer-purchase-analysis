CREATE DATABASE IF NOT EXISTS customer_analytics;
USE customer_analytics;

-- Optional data cleanup for total_amount before analytics.
UPDATE stg_orders
SET total_amount = COALESCE(quantity, 0) * COALESCE(unit_price, 0)
WHERE total_amount IS NULL
   OR total_amount <= 0;

-- 1. Top-line customer KPI
DROP VIEW IF EXISTS kpi_summary_vw;
CREATE VIEW kpi_summary_vw AS
SELECT
    COUNT(DISTINCT customer_id) AS total_customers,
    COUNT(DISTINCT invoice_no) AS total_orders,
    SUM(total_amount) AS total_revenue,
    ROUND(SUM(total_amount) / NULLIF(COUNT(DISTINCT invoice_no), 0), 2) AS avg_order_value,
    ROUND(SUM(total_amount) / NULLIF(COUNT(DISTINCT customer_id), 0), 2) AS avg_revenue_per_customer
FROM stg_orders;

-- 2. Repeat purchase rate
DROP VIEW IF EXISTS repeat_purchase_rate_vw;
CREATE VIEW repeat_purchase_rate_vw AS
WITH cust AS (
    SELECT customer_id, COUNT(DISTINCT invoice_no) AS n_orders
    FROM stg_orders
    GROUP BY customer_id
)
SELECT
    ROUND(
        SUM(CASE WHEN n_orders > 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) * 100,
        2
    ) AS repeat_purchase_rate_pct
FROM cust;

-- 3. Top 10 customers by revenue
SELECT customer_id, SUM(total_amount) AS total_revenue
FROM stg_orders
GROUP BY customer_id
ORDER BY total_revenue DESC
LIMIT 10;

-- 4. New vs repeat customers by month
DROP VIEW IF EXISTS new_vs_repeat_vw;
CREATE VIEW new_vs_repeat_vw AS
WITH first_purchase AS (
    SELECT customer_id, MIN(invoice_date) AS first_date
    FROM stg_orders
    GROUP BY customer_id
)
SELECT
    DATE_FORMAT(so.invoice_date, '%Y-%m') AS ym,
    COUNT(CASE WHEN DATE_FORMAT(so.invoice_date, '%Y-%m') = DATE_FORMAT(fp.first_date, '%Y-%m') THEN so.customer_id END) AS new_customer,
    COUNT(CASE WHEN DATE_FORMAT(so.invoice_date, '%Y-%m') > DATE_FORMAT(fp.first_date, '%Y-%m') THEN so.customer_id END) AS repeat_customers
FROM stg_orders AS so
JOIN first_purchase AS fp
  ON so.customer_id = fp.customer_id
GROUP BY DATE_FORMAT(so.invoice_date, '%Y-%m')
ORDER BY ym;

-- 5. Customer order frequency distribution
DROP VIEW IF EXISTS frequency_distribution_vw;
CREATE VIEW frequency_distribution_vw AS
WITH cust AS (
    SELECT customer_id, COUNT(DISTINCT invoice_no) AS n_orders
    FROM stg_orders
    GROUP BY customer_id
)
SELECT
    customer_id,
    n_orders,
    CASE
        WHEN n_orders = 1 THEN 'one-time'
        WHEN n_orders BETWEEN 2 AND 5 THEN 'Casual'
        WHEN n_orders BETWEEN 6 AND 10 THEN 'Regular'
        WHEN n_orders BETWEEN 11 AND 20 THEN 'Loyal'
        ELSE 'VIP'
    END AS frequency_flag
FROM cust;

-- 6. Churn signal
SELECT
    customer_id,
    DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) AS days_inactive,
    COUNT(DISTINCT invoice_no) AS total_orders,
    SUM(total_amount) AS lifetime_revenue
FROM stg_orders
GROUP BY customer_id
HAVING DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) >= 90
   AND COUNT(DISTINCT invoice_no) >= 3
ORDER BY lifetime_revenue DESC;

-- 7. One-and-done products (bought once, never again)
DROP VIEW IF EXISTS vw_one_and_done;
CREATE VIEW vw_one_and_done AS
SELECT
    `description`,
    COUNT(DISTINCT customer_id) AS buyers
FROM stg_orders
WHERE customer_id IN (
    SELECT customer_id
    FROM stg_orders
    GROUP BY customer_id
    HAVING COUNT(DISTINCT invoice_no) = 1
)
GROUP BY `description`
HAVING COUNT(DISTINCT customer_id) >= 10
ORDER BY buyers DESC
LIMIT 10;

-- 8. Top products driving repeat purchases
DROP VIEW IF EXISTS repeat_drivers_vw;
CREATE VIEW repeat_drivers_vw AS
SELECT
    `description`,
    COUNT(DISTINCT customer_id) AS unique_customers,
    COUNT(DISTINCT invoice_no) AS times_ordered,
    ROUND(COUNT(DISTINCT invoice_no) / NULLIF(COUNT(DISTINCT customer_id), 0), 2) AS orders_per_customer
FROM stg_orders
GROUP BY `description`
HAVING COUNT(DISTINCT customer_id) >= 20
ORDER BY orders_per_customer DESC
LIMIT 10;

-- 9. Revenue by country
SELECT
    country,
    COUNT(DISTINCT customer_id) AS total_customers,
    SUM(total_amount) AS total_revenue,
    ROUND(SUM(total_amount) / NULLIF(COUNT(DISTINCT customer_id), 0), 2) AS avg_revenue_per_customer
FROM stg_orders
GROUP BY country
ORDER BY total_revenue DESC
LIMIT 10;

-- 10. Monthly active customers trend
SELECT
    DATE_FORMAT(invoice_date, '%Y-%m') AS ym,
    COUNT(DISTINCT customer_id) AS active_customers,
    SUM(total_amount) AS revenue
FROM stg_orders
GROUP BY DATE_FORMAT(invoice_date, '%Y-%m')
ORDER BY ym;

-- 11. Customers ranked by spend within country
SELECT
    country,
    customer_id,
    revenue,
    RANK() OVER (PARTITION BY country ORDER BY revenue DESC) AS customer_rank
FROM (
    SELECT
        country,
        customer_id,
        SUM(total_amount) AS revenue
    FROM stg_orders
    GROUP BY country, customer_id
) AS t;

-- 12. Days since last order (live churn score)
DROP VIEW IF EXISTS churn_status_vw;
CREATE VIEW churn_status_vw AS
SELECT
    customer_id,
    MAX(invoice_date) AS last_date,
    DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) AS days_inactive,
    CASE
        WHEN DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) <= 30 THEN 'Active'
        WHEN DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) <= 90 THEN 'Cooling'
        WHEN DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) <= 180 THEN 'At-risk'
        ELSE 'Churned'
    END AS churn_flag
FROM stg_orders
GROUP BY customer_id;

-- 13. Average days between orders per customer
WITH diff AS (
    SELECT
        customer_id,
        invoice_date,
        LAG(invoice_date) OVER (PARTITION BY customer_id ORDER BY invoice_date) AS prev_date
    FROM (
        SELECT DISTINCT customer_id, invoice_date
        FROM stg_orders
    ) AS t
)
SELECT
    customer_id,
    ROUND(AVG(DATEDIFF(invoice_date, prev_date)), 2) AS avg_days_btw_orders
FROM diff
WHERE prev_date IS NOT NULL
GROUP BY customer_id
ORDER BY avg_days_btw_orders DESC;

-- 14. Customer lifetime value distribution
DROP VIEW IF EXISTS vw_clv_distribution;
CREATE VIEW vw_clv_distribution AS
WITH clv AS (
    SELECT
        customer_id,
        SUM(total_amount) AS revenue,
        COUNT(DISTINCT invoice_no) AS orders,
        DATEDIFF(MAX(invoice_date), MIN(invoice_date)) AS lifespan_days
    FROM stg_orders
    GROUP BY customer_id
)
SELECT
    customer_id,
    revenue AS clv,
    orders,
    ROUND(revenue / NULLIF(orders, 0), 2) AS aov,
    lifespan_days
FROM clv
ORDER BY clv DESC;

-- 15. RFM scoring
WITH base AS (
    SELECT
        customer_id,
        DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) AS recency,
        COUNT(DISTINCT invoice_no) AS frequency,
        SUM(total_amount) AS monetary
    FROM stg_orders
    GROUP BY customer_id
),
scored AS (
    SELECT
        customer_id,
        recency,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency) AS f_score,
        NTILE(5) OVER (ORDER BY monetary) AS m_score
    FROM base
)
SELECT
    customer_id,
    recency,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    (r_score + f_score + m_score) AS rfm_score
FROM scored;

-- 16. Cohort retention matrix
DROP VIEW IF EXISTS vw_cohort;
CREATE VIEW vw_cohort AS
WITH first_order AS (
    SELECT
        customer_id,
        DATE_FORMAT(MIN(invoice_date), '%Y-%m') AS cohort_month
    FROM stg_orders
    GROUP BY customer_id
),
activity AS (
    SELECT
        so.customer_id,
        fo.cohort_month,
        DATE_FORMAT(so.invoice_date, '%Y-%m') AS active_month,
        PERIOD_DIFF(
            DATE_FORMAT(so.invoice_date, '%Y%m'),
            DATE_FORMAT(DATE(CONCAT(fo.cohort_month, '-01')), '%Y%m')
        ) AS month_number
    FROM stg_orders AS so
    JOIN first_order AS fo
      ON so.customer_id = fo.customer_id
)
SELECT
    cohort_month,
    month_number,
    COUNT(DISTINCT customer_id) AS active_customers
FROM activity
GROUP BY cohort_month, month_number
ORDER BY cohort_month, month_number;

-- 17. AOV by customer segment
WITH freq AS (
    SELECT customer_id, COUNT(DISTINCT invoice_no) AS n_orders
    FROM stg_orders
    GROUP BY customer_id
),
seg AS (
    SELECT
        customer_id,
        CASE
            WHEN n_orders = 1 THEN 'One-Time'
            WHEN n_orders <= 3 THEN 'Casual'
            WHEN n_orders <= 6 THEN 'Regular'
            ELSE 'Loyal'
        END AS segment
    FROM freq
)
SELECT
    s.segment,
    COUNT(DISTINCT so.invoice_no) AS orders,
    ROUND(SUM(so.total_amount) / NULLIF(COUNT(DISTINCT so.invoice_no), 0), 2) AS aov
FROM stg_orders AS so
JOIN seg AS s USING (customer_id)
GROUP BY s.segment;

-- 18. First-order value vs lifetime value
DROP VIEW IF EXISTS vw_fov_ltv;
CREATE VIEW vw_fov_ltv AS
WITH first_order AS (
    SELECT
        customer_id,
        invoice_no,
        ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY invoice_date) AS rn
    FROM (
        SELECT DISTINCT customer_id, invoice_no, invoice_date
        FROM stg_orders
    ) AS d
),
fov AS (
    SELECT
        o.customer_id,
        SUM(o.total_amount) AS first_order_value
    FROM stg_orders AS o
    JOIN first_order AS f
      ON o.customer_id = f.customer_id
     AND o.invoice_no = f.invoice_no
    WHERE f.rn = 1
    GROUP BY o.customer_id
),
ltv AS (
    SELECT customer_id, SUM(total_amount) AS lifetime_value
    FROM stg_orders
    GROUP BY customer_id
)
SELECT
    fov.customer_id,
    fov.first_order_value,
    ltv.lifetime_value,
    ROUND(ltv.lifetime_value / NULLIF(fov.first_order_value, 0), 2) AS ltv_to_fov_ratio
FROM fov
JOIN ltv USING (customer_id)
ORDER BY lifetime_value DESC
LIMIT 50;

-- 19. RFM segment assignment
DROP VIEW IF EXISTS vw_customer_segments;
CREATE VIEW vw_customer_segments AS
WITH rfm AS (
    SELECT
        customer_id,
        recency,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency DESC) AS r,
        NTILE(5) OVER (ORDER BY frequency) AS f,
        NTILE(5) OVER (ORDER BY monetary) AS m
    FROM (
        SELECT
            customer_id,
            DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) AS recency,
            COUNT(DISTINCT invoice_no) AS frequency,
            SUM(total_amount) AS monetary
        FROM stg_orders
        GROUP BY customer_id
    ) AS base
)
SELECT
    customer_id,
    r,
    f,
    m,
    CASE
        WHEN r >= 4 AND f >= 4 AND m >= 4 THEN 'VIP / Champions'
        WHEN r >= 4 AND f >= 3 THEN 'Loyal Customers'
        WHEN r >= 4 AND f <= 2 THEN 'New Customers'
        WHEN r <= 2 AND f >= 4 THEN 'At-Risk'
        WHEN r <= 2 AND f <= 2 AND m >= 3 THEN 'Hibernating'
        WHEN r <= 1 THEN 'Lost'
        ELSE 'Others'
    END AS segment
FROM rfm;

-- Power BI master view
DROP VIEW IF EXISTS customer_mart;
CREATE VIEW customer_mart AS
WITH base AS (
    SELECT
        customer_id,
        country,
        MIN(invoice_date) AS first_order_date,
        MAX(invoice_date) AS last_order_date,
        COUNT(DISTINCT invoice_no) AS frequency,
        SUM(total_amount) AS monetary,
        DATEDIFF((SELECT MAX(invoice_date) FROM stg_orders), MAX(invoice_date)) AS recency
    FROM stg_orders
    GROUP BY customer_id, country
),
scored AS (
    SELECT
        *,
        NTILE(5) OVER (ORDER BY recency DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency) AS f_score,
        NTILE(5) OVER (ORDER BY monetary) AS m_score
    FROM base
)
SELECT
    *,
    (r_score + f_score + m_score) AS rfm_total,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'VIP / Champions'
        WHEN r_score >= 4 AND f_score >= 3 THEN 'Loyal'
        WHEN r_score >= 4 AND f_score <= 2 THEN 'New'
        WHEN r_score <= 2 AND f_score >= 4 THEN 'At-Risk'
        WHEN r_score <= 2 AND f_score <= 2 AND m_score >= 3 THEN 'Hibernating'
        WHEN r_score <= 1 THEN 'Lost'
        ELSE 'Others'
    END AS segment,
    ROUND(monetary / NULLIF(frequency, 0), 2) AS aov,
    DATEDIFF(last_order_date, first_order_date) AS lifespan_days
FROM scored;

SELECT * FROM kpi_summary_vw;
SELECT COUNT(DISTINCT invoice_no) AS invoice_count FROM stg_orders;