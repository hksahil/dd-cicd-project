#!/usr/bin/env bash
# Runs every data test in tests/ against one database.
# A test is a SELECT that returns the bad rows: 0 rows = PASS.
# Exits 1 if any test fails, which fails the GitHub check.
#
#   bash scripts/run_tests.sh ANALYTICS_PR_7
set -uo pipefail

DB="${1:?Usage: run_tests.sh <DATABASE>}"
SNOW_CONN_FLAGS="${SNOW_CONN_FLAGS:--x}"
failed=0
summary="| Test | Result | Bad rows |\n| --- | --- | --- |\n"

for f in tests/*.sql; do
  name="$(basename "${f}" .sql)"
  # shellcheck disable=SC2086
  if ! out="$(snow sql ${SNOW_CONN_FLAGS} -f "${f}" -D "db=${DB}" --format JSON)"; then
    echo "ERROR  ${name} (the query itself failed)"
    summary+="| ${name} | ERROR | - |\n"
    failed=1
    continue
  fi

  rows="$(echo "${out}" | jq 'flatten | length')"
  if [ "${rows}" -gt 0 ]; then
    echo "FAIL   ${name}: ${rows} bad row(s)"
    echo "${out}" | jq -c 'flatten | .[:5][]'
    summary+="| ${name} | FAIL | ${rows} |\n"
    failed=1
  else
    echo "PASS   ${name}"
    summary+="| ${name} | PASS | 0 |\n"
  fi
done

# Show a results table on the GitHub run page
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  printf "### Data tests on %s\n\n%b" "${DB}" "${summary}" >> "${GITHUB_STEP_SUMMARY}"
fi

exit "${failed}"
