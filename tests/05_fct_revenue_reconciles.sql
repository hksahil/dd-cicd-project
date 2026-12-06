-- Revenue in the mart must equal completed revenue in staging.
-- Catches joins that silently drop or double-count orders.
WITH mart AS (
  SELECT COALESCE(SUM(REVENUE), 0) AS REVENUE FROM <% db %>.MARTS.FCT_DAILY_SALES
),
stg AS (
  SELECT COALESCE(SUM(AMOUNT), 0) AS REVENUE FROM <% db %>.STAGING.STG_ORDERS WHERE STATUS = 'completed'
)
SELECT mart.REVENUE AS MART_REVENUE, stg.REVENUE AS STAGING_REVENUE
FROM mart, stg
WHERE mart.REVENUE <> stg.REVENUE
