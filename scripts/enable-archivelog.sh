#!/bin/bash

echo "=========================================="
echo "Enabling ARCHIVELOG Mode in Oracle"
echo "=========================================="
echo ""
echo "This script enables ARCHIVELOG mode which is required for"
echo "continuous CDC. Run this AFTER the container is fully started."
echo ""

# Check if Oracle container is running
if ! docker ps | grep -q oracle-source; then
  echo "❌ Oracle container is not running!"
  echo "Start it first with: docker-compose up -d oracle"
  exit 1
fi

echo "Enabling ARCHIVELOG mode..."

# Wait for Oracle to be ready
echo "Waiting for Oracle to be ready..."
for i in {1..30}; do
  if docker exec oracle-source /home/oracle/healthcheck.sh &>/dev/null; then
    echo "✓ Oracle is ready"
    break
  fi
  if [ $i -eq 30 ]; then
    echo "❌ Oracle is not ready after 30 attempts"
    exit 1
  fi
  sleep 2
done

# Enable ARCHIVELOG mode (database will restart itself)
docker exec oracle-source bash -c '
export ORACLE_HOME=/opt/oracle/product/19c/dbhome_1
export ORACLE_SID=ORCLCDB
export PATH=$ORACLE_HOME/bin:$PATH

nohup sqlplus -S / as sysdba > /tmp/archivelog.log 2>&1 << EOF &
SHUTDOWN IMMEDIATE;
STARTUP MOUNT;
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;
ALTER PLUGGABLE DATABASE ORCLPDB1 OPEN;
EXIT;
EOF

# Wait for the background job
wait
cat /tmp/archivelog.log
'

if [ $? -eq 0 ]; then
  echo ""
  echo "✓ ARCHIVELOG mode enabled successfully!"
  echo ""
  echo "Verify with:"
  echo "docker exec oracle-source sqlplus -S / as sysdba <<< 'ARCHIVE LOG LIST; EXIT;'"
else
  echo ""
  echo "❌ Failed to enable ARCHIVELOG mode"
  exit 1
fi
