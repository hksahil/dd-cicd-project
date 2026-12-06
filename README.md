# Analytics CI on Snowflake (teaching demo)

Every pull request builds the analytics layer in a throwaway Snowflake
database (a zero-copy clone of production raw data), runs data tests, and
drops the database. Merging to `main` deploys the same SQL to production.

```
pull request ──> ANALYTICS_PR_<n>  (clone RAW, deploy sql/, run tests/, drop)
merge to main ─> ANALYTICS         (deploy sql/, smoke test)
```

## Repo layout

| Path | What it is |
| --- | --- |
| `setup/00_one_time_setup.sql` | Run once by hand as ACCOUNTADMIN: warehouse, roles, raw data, 2 OIDC service users |
| `sql/` | The analytics code, deployed in file-name order. Uses `<% db %>`, never a fixed database name |
| `tests/` | Data tests. Each is a SELECT that returns the bad rows: 0 rows = pass |
| `scripts/deploy.sh` | Runs every `sql/` file against one database |
| `scripts/run_tests.sh` | Runs every test, prints PASS/FAIL, fails the job if any test fails |
| `.github/workflows/ci.yml` | Pull-request check |
| `.github/workflows/deploy.yml` | Production deploy on merge |

## Set up (about 15 minutes)

1. Create a GitHub repo and push these files.
2. In `setup/00_one_time_setup.sql`, replace `<owner>/<repo>` (2 places) and run it in Snowsight as ACCOUNTADMIN.
3. In GitHub: Settings > Secrets and variables > Actions > New repository secret:
   `SNOWFLAKE_ACCOUNT` = your account identifier, for example `myorg-myaccount`.
4. In GitHub: Settings > Branches > add a rule for `main`: require a pull request and require the
   status check `build-and-test`.

No passwords or keys are stored: GitHub signs in to Snowflake with a short-lived OIDC token
(workload identity federation, Snowflake CLI 3.11 or later).

## Expected results on the sample data

- `STAGING.STG_ORDERS`: 10 rows (13 raw rows minus 1 duplicate, 1 negative amount, 1 missing customer)
- `MARTS.FCT_DAILY_SALES`: total revenue 9,850.50
- All 5 tests pass

## Classroom demo: break it on purpose

On a new branch, delete the `QUALIFY ...` line in `sql/02_staging.sql` and open a pull request.
CI fails on `01_stg_orders_unique_order_id` (order 1006 appears twice) and the merge button stays
blocked. Put the line back, push, and the check turns green.

## Run it from your laptop

```bash
snow connection add          # name it "dev"
SNOW_CONN_FLAGS="-c dev" bash scripts/deploy.sh ANALYTICS_DEV_<yourname>
SNOW_CONN_FLAGS="-c dev" bash scripts/run_tests.sh ANALYTICS_DEV_<yourname>
```

Create the dev database first with
`CREATE DATABASE ANALYTICS_DEV_<yourname>; CREATE SCHEMA ANALYTICS_DEV_<yourname>.RAW CLONE ANALYTICS.RAW;`

## If OIDC is not available to you

Use key-pair authentication instead: create the service users with `RSA_PUBLIC_KEY`, store the
private key in GitHub secrets, and follow the "Key pair authentication" section of Snowflake's
GitHub Actions guide. Nothing else in the repo changes.
