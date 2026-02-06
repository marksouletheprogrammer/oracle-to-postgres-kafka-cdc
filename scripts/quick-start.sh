#!/bin/bash

set -e

echo "=========================================="
echo "Oracle to Postgres CDC Pipeline"
echo "Quick Start Script"
echo "=========================================="

echo ""
echo "Step 1: Starting Docker services..."
echo "✅ Using native ARM64 Oracle image - fast startup on Apple Silicon!"
docker-compose up -d

echo ""
echo "Step 2: Waiting for services to be healthy..."
echo "Checking Oracle (first start takes ~2 minutes to initialize database)..."
echo "Tip: Run 'docker logs oracle-source -f' in another terminal to watch progress"

# Wait for Oracle
for i in {1..30}; do
  # Check if container is running first
  if ! docker ps | grep -q oracle-source; then
    echo "  ❌ Oracle container stopped unexpectedly. Check logs: docker logs oracle-source"
    exit 1
  fi
  
  # Check if Oracle is ready
  if docker exec oracle-source healthcheck.sh &>/dev/null; then
    echo "✓ Oracle is ready!"
    break
  fi
  
  if [ $i -eq 30 ]; then
    echo "  ⚠️  Oracle is taking longer than expected. Check logs: docker logs oracle-source -f"
    exit 1
  fi
  
  echo "  Waiting for Oracle... ($i/30)"
  sleep 5
done

# Wait for Kafka Connect
echo "Checking Kafka Connect..."
for i in {1..20}; do
  if curl -s http://localhost:8083/ > /dev/null 2>&1; then
    echo "✓ Kafka Connect is ready!"
    break
  fi
  echo "  Waiting for Kafka Connect... ($i/20)"
  sleep 3
done

# Wait for Schema Registry
echo "Checking Schema Registry..."
for i in {1..10}; do
  if curl -s http://localhost:8081/subjects > /dev/null 2>&1; then
    echo "✓ Schema Registry is ready!"
    break
  fi
  echo "  Waiting for Schema Registry... ($i/10)"
  sleep 2
done

echo ""
echo "Step 3: Deploying connectors..."
./scripts/setup-connectors.sh

echo ""
echo "=========================================="
echo "🎉 CDC Pipeline is Ready!"
echo "=========================================="
echo ""
echo "Next Steps:"
echo "1. Open Kafka UI: http://localhost:8080"
echo "2. View topics and messages with Avro schemas"
echo "3. Test CDC by running:"
echo "   docker exec -it oracle-source sqlplus testuser/testuser@XEPDB1"
echo "   Then INSERT, UPDATE, or DELETE data"
echo ""
echo "4. Verify data in Postgres:"
echo "   docker exec -it postgres-target psql -U postgres -d targetdb"
echo "   SELECT * FROM cdc_target.customers;"
echo "=========================================="
