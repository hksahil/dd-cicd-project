-- No order may have a negative amount.
SELECT ORDER_ID, AMOUNT
FROM <% db %>.STAGING.STG_ORDERS
WHERE AMOUNT < 0
