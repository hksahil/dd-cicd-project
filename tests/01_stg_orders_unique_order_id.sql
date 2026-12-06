-- A test is a query that returns the BAD rows. Zero rows = pass.
-- Each order must appear once in staging.
SELECT ORDER_ID, COUNT(*) AS COPIES
FROM <% db %>.STAGING.STG_ORDERS
GROUP BY ORDER_ID
HAVING COUNT(*) > 1
