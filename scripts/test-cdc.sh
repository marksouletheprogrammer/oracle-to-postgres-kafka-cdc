#!/bin/bash

echo "=========================================="
echo "Testing CDC Pipeline"
echo "=========================================="

echo ""
echo "Getting current counts..."
ORACLE_BEFORE=$(docker exec oracle-source sqlplus -S testuser/testuser@XEPDB1 <<< "SET PAGESIZE 0 FEEDBACK OFF VERIFY OFF HEADING OFF; SELECT COUNT(*) FROM CUSTOMERS; EXIT;" 2>/dev/null | tr -d ' \n')
POSTGRES_BEFORE=$(docker exec postgres-target psql -U postgres -d targetdb -t -c "SELECT COUNT(*) FROM cdc_target.customers;" 2>/dev/null | tr -d ' \n')

echo "Oracle count: $ORACLE_BEFORE"
echo "Postgres count: $POSTGRES_BEFORE"

echo ""
echo "Inserting test data into Oracle..."
docker exec -i oracle-source sqlplus -S testuser/testuser@XEPDB1 << 'EOF'
SET ECHO ON
INSERT INTO CUSTOMERS (ID, NAME, EMAIL, PHONE) 
VALUES (100, 'CDC Test User', 'cdc.test@email.com', '555-TEST');
COMMIT;
EXIT;
EOF

echo ""
echo "Waiting 5 seconds for CDC to propagate..."
sleep 5

echo ""
echo "Checking if data appeared in Postgres..."
docker exec postgres-target psql -U postgres -d targetdb -c "SELECT * FROM cdc_target.customers WHERE id = 100;"

echo ""
echo "Getting final counts..."
ORACLE_AFTER=$(docker exec oracle-source sqlplus -S testuser/testuser@XEPDB1 <<< "SET PAGESIZE 0 FEEDBACK OFF VERIFY OFF HEADING OFF; SELECT COUNT(*) FROM CUSTOMERS; EXIT;" 2>/dev/null | tr -d ' \n')
POSTGRES_AFTER=$(docker exec postgres-target psql -U postgres -d targetdb -t -c "SELECT COUNT(*) FROM cdc_target.customers;" 2>/dev/null | tr -d ' \n')

echo "Oracle count: $ORACLE_AFTER (was $ORACLE_BEFORE)"
echo "Postgres count: $POSTGRES_AFTER (was $POSTGRES_BEFORE)"

if [ "$ORACLE_AFTER" = "$POSTGRES_AFTER" ]; then
  echo ""
  echo "✓ CDC is working! Counts match."
else
  echo ""
  echo "⚠ Counts don't match. CDC may need more time or has issues."
fi

echo ""
echo "View messages in Kafka UI: http://localhost:8080"
