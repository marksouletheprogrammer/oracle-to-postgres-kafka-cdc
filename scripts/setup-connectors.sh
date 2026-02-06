#!/bin/bash

set -e

echo "=========================================="
echo "Setting up Kafka Connect Connectors"
echo "=========================================="

# Wait for Kafka Connect to be ready
echo "Waiting for Kafka Connect to be ready..."
until curl -s http://localhost:8083/ > /dev/null; do
  echo "  Kafka Connect is not ready yet. Waiting..."
  sleep 5
done
echo "✓ Kafka Connect is ready!"

# Deploy Oracle Source Connector
echo ""
echo "Deploying Oracle Source Connector..."
RESPONSE=$(curl -s -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d @kafka-connect/connectors/oracle-source.json)

if echo "$RESPONSE" | grep -q '"error_code"'; then
  echo "✗ Failed to deploy Oracle Source Connector"
  echo "$RESPONSE"
  exit 1
else
  echo "✓ Oracle Source Connector deployed successfully!"
fi

# Wait a bit for the source connector to initialize
echo ""
echo "Waiting for Oracle connector to initialize..."
sleep 10

# Deploy Postgres Sink Connector
echo ""
echo "Deploying Postgres Sink Connector..."
RESPONSE=$(curl -s -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d @kafka-connect/connectors/postgres-sink.json)

if echo "$RESPONSE" | grep -q '"error_code"'; then
  echo "✗ Failed to deploy Postgres Sink Connector"
  echo "$RESPONSE"
  exit 1
else
  echo "✓ Postgres Sink Connector deployed successfully!"
fi

# Display connector status
echo ""
echo "=========================================="
echo "Connector Status"
echo "=========================================="

sleep 5

echo ""
echo "Oracle Source Connector:"
curl -s http://localhost:8083/connectors/oracle-source-connector/status | jq '.'

echo ""
echo "Postgres Sink Connector:"
curl -s http://localhost:8083/connectors/postgres-sink-connector/status | jq '.'

echo ""
echo "=========================================="
echo "Available Topics:"
echo "=========================================="
docker exec kafka-broker kafka-topics --list --bootstrap-server localhost:9092 | grep -E "oracle|connect"

echo ""
echo "=========================================="
echo "Setup Complete!"
echo "=========================================="
echo "Open Kafka UI at: http://localhost:8080"
echo "To test CDC, run: ./scripts/insert-test-data.sql"
