#!/usr/bin/env bash
# Deploys every file in sql/ to one database, in file-name order.
#
#   bash scripts/deploy.sh ANALYTICS_PR_7      # CI
#   bash scripts/deploy.sh ANALYTICS           # production
#
# In CI the connection comes from environment variables (-x).
# Locally, pick a saved connection instead:
#   SNOW_CONN_FLAGS="-c dev" bash scripts/deploy.sh ANALYTICS_DEV_ASHA
set -euo pipefail

DB="${1:?Usage: deploy.sh <DATABASE>}"
SNOW_CONN_FLAGS="${SNOW_CONN_FLAGS:--x}"

for f in sql/*.sql; do
  echo "::group::Deploy ${f} -> ${DB}"
  # shellcheck disable=SC2086
  snow sql ${SNOW_CONN_FLAGS} -f "${f}" -D "db=${DB}"
  echo "::endgroup::"
done

echo "Deployed $(ls sql/*.sql | wc -l | tr -d ' ') file(s) to ${DB}."
