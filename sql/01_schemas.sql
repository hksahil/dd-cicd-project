-- Schemas for the analytics layer.
-- <% db %> is filled in by the Snowflake CLI (-D "db=...").
-- CI passes a throwaway PR database; production passes ANALYTICS.

CREATE SCHEMA IF NOT EXISTS <% db %>.STAGING;
CREATE SCHEMA IF NOT EXISTS <% db %>.MARTS;
