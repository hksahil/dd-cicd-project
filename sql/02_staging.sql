-- Staging: clean the raw data, one view per source table.
-- Never write a database name here: always <% db %>.

CREATE OR REPLACE VIEW <% db %>.STAGING.STG_CUSTOMERS AS
SELECT
  CUSTOMER_ID,
  INITCAP(TRIM(CUSTOMER_NAME)) AS CUSTOMER_NAME,
  INITCAP(TRIM(CITY))          AS CITY,
  SIGNUP_DATE
FROM <% db %>.RAW.CUSTOMERS;

CREATE OR REPLACE VIEW <% db %>.STAGING.STG_ORDERS AS
SELECT
  ORDER_ID,
  CUSTOMER_ID,
  ORDER_TS::DATE  AS ORDER_DATE,
  LOWER(STATUS)   AS STATUS,
  AMOUNT
FROM <% db %>.RAW.ORDERS
WHERE CUSTOMER_ID IS NOT NULL          -- drop orders with no customer
  AND AMOUNT >= 0   ;                   -- drop impossible amounts
-- QUALIFY ROW_NUMBER() OVER (PARTITION BY ORDER_ID ORDER BY ORDER_TS DESC) = 1;  -- remove duplicate loads
