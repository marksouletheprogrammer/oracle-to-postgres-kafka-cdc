#!/bin/bash

echo "=========================================="
echo "CDC Pipeline Health Check"
echo "=========================================="

# Check Docker services
echo ""
echo "Docker Services Status:"
echo "----------------------------------------"
docker-compose ps

# Check Oracle
echo ""
echo "Oracle Database:"
echo "----------------------------------------"
if docker exec oracle-source sqlplus -S testuser/testuser@XEPDB1 <<< "SELECT COUNT(*) AS CUSTOMER_COUNT FROM CUSTOMERS; EXIT;" 2>/dev/null | grep -E "[0-9]+"; then
  echo "✓ Oracle is accessible"
else
  echo "✗ Oracle is not accessible"
fi

# Check Postgres
echo ""
echo "PostgreSQL Database:"
echo "----------------------------------------"
if docker exec postgres-target psql -U postgres -d targetdb -c "SELECT COUNT(*) AS customer_count FROM cdc_target.customers;" 2>/dev/null; then
  echo "✓ Postgres is accessible"
else
  echo "✗ Postgres is not accessible"
fi

# Check Kafka
echo ""
echo "Kafka Topics:"
echo "----------------------------------------"
docker exec kafka-broker kafka-topics --list --bootstrap-server localhost:9092 2>/dev/null | grep -E "oracle|connect" || echo "No CDC topics found yet"

# Check Schema Registry
echo ""
echo "Schema Registry Subjects:"
echo "----------------------------------------"
curl -s http://localhost:8081/subjects 2>/dev/null | jq '.' || echo "Schema Registry not accessible"

# Check Kafka Connect
echo ""
echo "Kafka Connect Connectors:"
echo "----------------------------------------"
curl -s http://localhost:8083/connectors 2>/dev/null | jq '.' || echo "No connectors deployed yet"

# Check connector status if they exist
if curl -s http://localhost:8083/connectors 2>/dev/null | grep -q "oracle-source-connector"; then
  echo ""
  echo "Oracle Source Connector Status:"
  echo "----------------------------------------"
  curl -s http://localhost:8083/connectors/oracle-source-connector/status | jq '.connector.state, .tasks[0].state'
fi

if curl -s http://localhost:8083/connectors 2>/dev/null | grep -q "postgres-sink-connector"; then
  echo ""
  echo "Postgres Sink Connector Status:"
  echo "----------------------------------------"
  curl -s http://localhost:8083/connectors/postgres-sink-connector/status | jq '.connector.state, .tasks[0].state'
fi

# Compare data counts
echo ""
echo "=========================================="
echo "Data Comparison:"
echo "=========================================="
ORACLE_COUNT=$(docker exec oracle-source sqlplus -S testuser/testuser@XEPDB1 <<< "SET PAGESIZE 0 FEEDBACK OFF VERIFY OFF HEADING OFF; SELECT COUNT(*) FROM CUSTOMERS; EXIT;" 2>/dev/null | tr -d ' \n')
POSTGRES_COUNT=$(docker exec postgres-target psql -U postgres -d targetdb -t -c "SELECT COUNT(*) FROM cdc_target.customers;" 2>/dev/null | tr -d ' \n')

echo "Oracle customer count: ${ORACLE_COUNT:-N/A}"
echo "Postgres customer count: ${POSTGRES_COUNT:-N/A}"

if [ "$ORACLE_COUNT" = "$POSTGRES_COUNT" ] && [ -n "$ORACLE_COUNT" ]; then
  echo "✓ Data counts match!"
else
  echo "⚠ Data counts differ or unavailable"
fi

echo ""
echo "=========================================="
echo "Access Points:"
echo "=========================================="
echo "Kafka UI:        http://localhost:8080"
echo "Kafka Connect:   http://localhost:8083"
echo "Schema Registry: http://localhost:8081"
echo "Oracle:          localhost:1521/XEPDB1 (testuser/testuser)"
echo "Postgres:        localhost:5432/targetdb (postgres/postgres)"
