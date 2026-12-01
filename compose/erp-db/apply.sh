#!/bin/bash
# Creates LarkspanERP on a fresh SQL Server and applies the erp-db repository
# in file order: schema, then procedures. The same order the DBA team uses.
set -euo pipefail
SQL=(/opt/mssql-tools/bin/sqlcmd -S erp-db -U sa -P "$SA_PASSWORD" -b)

for _ in $(seq 1 60); do
  "${SQL[@]}" -Q "SELECT 1" >/dev/null 2>&1 && break
  sleep 2
done

"${SQL[@]}" -Q "IF DB_ID(N'LarkspanERP') IS NULL CREATE DATABASE LarkspanERP"
for f in /erp-db/schema/*.sql /erp-db/procedures/*.sql; do
  echo "applying ${f#/erp-db/}"
  "${SQL[@]}" -d LarkspanERP -i "$f"
done
