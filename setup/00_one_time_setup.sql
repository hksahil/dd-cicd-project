/* =====================================================================
   00_one_time_setup.sql
   Run ONCE, by hand, in a Snowsight worksheet as ACCOUNTADMIN.
   CI never runs this file. 

   Creates:
     CI_WH                 XSMALL warehouse for CI and deploys
     ANALYTICS_DEPLOYER    role that owns production (main-branch deploys)
     ANALYTICS_CI          role that builds throwaway PR databases
     ANALYTICS.RAW         production raw data (small sample, with flaws)
     GITHUB_CI_PR          service user for pull-request runs   (OIDC)
     GITHUB_CI_DEPLOY      service user for main-branch deploys (OIDC)

   Before running: replace <owner>/<repo> (2 places) with your GitHub
   repository, for example 'acme/analytics-ci-snowflake'.
   ===================================================================== */

USE ROLE ACCOUNTADMIN;

-- ---------------------------------------------------------------------
-- 1. Warehouse and roles
-- ---------------------------------------------------------------------
CREATE WAREHOUSE IF NOT EXISTS CI_WH
  WAREHOUSE_SIZE = XSMALL
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE;

CREATE ROLE IF NOT EXISTS ANALYTICS_DEPLOYER;
CREATE ROLE IF NOT EXISTS ANALYTICS_CI;
GRANT ROLE ANALYTICS_DEPLOYER TO ROLE SYSADMIN;
GRANT ROLE ANALYTICS_CI       TO ROLE SYSADMIN;

GRANT USAGE ON WAREHOUSE CI_WH TO ROLE ANALYTICS_DEPLOYER;
GRANT USAGE ON WAREHOUSE CI_WH TO ROLE ANALYTICS_CI;
GRANT CREATE DATABASE ON ACCOUNT TO ROLE ANALYTICS_DEPLOYER;
GRANT CREATE DATABASE ON ACCOUNT TO ROLE ANALYTICS_CI;

-- ---------------------------------------------------------------------
-- 2. Production database with raw sample data
--    The raw data has 3 deliberate flaws that staging must clean:
--      order 1006 loaded twice, order 1011 has a negative amount,
--      order 1012 has no customer.
-- ---------------------------------------------------------------------
USE ROLE ANALYTICS_DEPLOYER;
USE WAREHOUSE CI_WH;

CREATE DATABASE IF NOT EXISTS ANALYTICS;
CREATE SCHEMA IF NOT EXISTS ANALYTICS.RAW;

CREATE OR REPLACE TABLE ANALYTICS.RAW.CUSTOMERS (
  CUSTOMER_ID    NUMBER,
  CUSTOMER_NAME  VARCHAR,
  CITY           VARCHAR,
  SIGNUP_DATE    DATE
);

INSERT INTO ANALYTICS.RAW.CUSTOMERS VALUES
  (1, 'asha patil ',  'pune',      '2026-01-05'),
  (2, 'Ravi Kumar',   'Delhi',     '2026-01-18'),
  (3, 'meera iyer',   'bengaluru', '2026-02-02'),
  (4, 'John DSouza',  'Mumbai',    '2026-02-20'),
  (5, 'Fatima Khan',  ' hyderabad','2026-03-11');

CREATE OR REPLACE TABLE ANALYTICS.RAW.ORDERS (
  ORDER_ID     NUMBER,
  CUSTOMER_ID  NUMBER,
  ORDER_TS     TIMESTAMP_NTZ,
  STATUS       VARCHAR,
  AMOUNT       NUMBER(10,2)
);

INSERT INTO ANALYTICS.RAW.ORDERS VALUES
  (1001, 1,    '2026-04-01 10:15:00', 'COMPLETED', 1200.00),
  (1002, 2,    '2026-04-01 12:40:00', 'completed',  850.00),
  (1003, 3,    '2026-04-02 09:05:00', 'Completed', 2300.00),
  (1004, 1,    '2026-04-02 18:30:00', 'cancelled',  400.00),
  (1005, 4,    '2026-04-03 11:00:00', 'completed',  975.50),
  (1006, 5,    '2026-04-03 14:20:00', 'completed', 1500.00),
  (1006, 5,    '2026-04-03 14:20:00', 'completed', 1500.00),  -- duplicate load
  (1007, 2,    '2026-04-04 16:45:00', 'completed',  640.00),
  (1008, 3,    '2026-04-04 19:10:00', 'returned',   300.00),
  (1009, 4,    '2026-04-05 08:55:00', 'completed', 1825.00),
  (1010, 1,    '2026-04-05 13:35:00', 'completed',  560.00),
  (1011, 2,    '2026-04-05 15:00:00', 'completed',  -50.00),  -- bad amount
  (1012, NULL, '2026-04-05 17:25:00', 'completed',  700.00);  -- no customer

-- Let the CI role read production raw data, so it can clone it
GRANT USAGE  ON DATABASE ANALYTICS                       TO ROLE ANALYTICS_CI;
GRANT USAGE  ON SCHEMA   ANALYTICS.RAW                   TO ROLE ANALYTICS_CI;
GRANT SELECT ON ALL TABLES    IN SCHEMA ANALYTICS.RAW    TO ROLE ANALYTICS_CI;
GRANT SELECT ON FUTURE TABLES IN SCHEMA ANALYTICS.RAW    TO ROLE ANALYTICS_CI;

-- ---------------------------------------------------------------------
-- 3. Service users for GitHub Actions (no passwords, no keys)
--    GitHub proves who is calling with a short-lived OIDC token.
--    SUBJECT decides which workflow may use which user:
--      pull requests       -> GITHUB_CI_PR     (can only build PR databases)
--      pushes to main      -> GITHUB_CI_DEPLOY (can change production)
-- ---------------------------------------------------------------------
USE ROLE ACCOUNTADMIN;

CREATE USER IF NOT EXISTS GITHUB_CI_PR
  TYPE = SERVICE
  DEFAULT_ROLE = ANALYTICS_CI
  DEFAULT_WAREHOUSE = CI_WH
  WORKLOAD_IDENTITY = (
    TYPE = OIDC
    ISSUER = 'https://token.actions.githubusercontent.com'
    SUBJECT = 'repo:hksahil/dd-cicd-project:pull_request'
  );
GRANT ROLE ANALYTICS_CI TO USER GITHUB_CI_PR;

CREATE USER IF NOT EXISTS GITHUB_CI_DEPLOY
  TYPE = SERVICE
  DEFAULT_ROLE = ANALYTICS_DEPLOYER
  DEFAULT_WAREHOUSE = CI_WH
  WORKLOAD_IDENTITY = (
    TYPE = OIDC
    ISSUER = 'https://token.actions.githubusercontent.com'
    SUBJECT = 'repo:hksahil/dd-cicd-project:ref:refs/heads/main'
  );
GRANT ROLE ANALYTICS_DEPLOYER TO USER GITHUB_CI_DEPLOY;

-- ---------------------------------------------------------------------
-- 4. Check
-- ---------------------------------------------------------------------
SELECT 'customers' AS tbl, COUNT(*) AS row_count FROM ANALYTICS.RAW.CUSTOMERS   -- expect 5
UNION ALL
SELECT 'orders', COUNT(*) FROM ANALYTICS.RAW.ORDERS;                            -- expect 13

SHOW USERS LIKE 'GITHUB_CI%';
