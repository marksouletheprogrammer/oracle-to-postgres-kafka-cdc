# Oracle to Postgres CDC Pipeline with Kafka

A complete example demonstrating Change Data Capture (CDC) streaming from Oracle Database to PostgreSQL using Kafka, Debezium connectors, and Avro serialization.

## Architecture

```
Oracle Database (CUSTOMERS table)
        ↓ (LogMiner CDC)
Debezium Oracle Source Connector
        ↓ (Serialize to Avro)
Kafka Topic (oracle.TESTUSER.CUSTOMERS)
        ↓ (Schema Registry)
Debezium JDBC Sink Connector
        ↓ (Deserialize & Transform)
PostgreSQL Database (customers table)
```

## Prerequisites

- Docker + Docker Compose (any distribution).
- `curl` and `jq` for scripts (optional but recommended)

### Oracle 19c Download Required

You must download the Oracle 19c installer for your architecture before building the Docker image.

#### For ARM64 (Apple Silicon - M1/M2/M3/M4)

1. Go to [Oracle Database 19c ARM64 Downloads](https://www.oracle.com/database/technologies/oracle19c-linux-arm64-downloads.html)
2. Accept the license agreement
3. Download: **Oracle Database 19c (19.19) for Linux ARM (aarch64)**
   - **Exact File:** `LINUX.ARM64_1919000_db_home.zip` (~3.2 GB)
   - **Verify SHA256** checksum from download page
4. Place the downloaded file in the `oracle/` directory:
   ```bash
   mv ~/Downloads/LINUX.ARM64_1919000_db_home.zip oracle/
   ```
5. The `.env` file is already configured for ARM64 (default):
   ```
   ORACLE_INSTALLER=LINUX.ARM64_1919000_db_home.zip
   ```

#### For x86_64 (Intel/AMD)

1. Go to [Oracle Database Software Downloads](https://www.oracle.com/database/technologies/oracle-database-software-downloads.html)
2. Navigate to Oracle Database 19c section
3. Accept the license agreement
4. Download: **Oracle Database 19c (19.3.0.0.0) for Linux x86-64**
   - **Exact File:** `LINUX.X64_193000_db_home.zip` (~3.0 GB)
   - **Verify SHA256** checksum from download page
5. Place the downloaded file in the `oracle/` directory:
   ```bash
   mv ~/Downloads/LINUX.X64_193000_db_home.zip oracle/
   ```
6. Update the `.env` file to specify x86_64:
   ```bash
   # Edit .env file and change:
   ORACLE_INSTALLER=LINUX.X64_193000_db_home.zip
   ```

**Why Oracle 19c?** Oracle 23ai Free has database creation bugs on ARM64. Oracle 19c is stable and fully functional on both architectures.

## Quick Start

### 1. Build Oracle Image (First Time Only)

After placing the Oracle 19c zip file in the `oracle/` directory:

```bash
docker-compose build oracle
```

This takes **5-10 minutes** and only needs to be done once.

### 2. Start All Services

Use the quick-start script for fully automated setup:

```bash
./scripts/quick-start.sh
```

This will:
- Start all Docker services
- Wait for Oracle to be ready (includes automatic ARCHIVELOG mode enablement)
- Wait for Kafka Connect
- Deploy both connectors automatically

**OR Manual Step-by-Step:**

```bash
# Start services
docker-compose up -d

# Wait for Oracle to initialize (~2 minutes on first start)
# ARCHIVELOG mode is enabled automatically

# Deploy connectors
./scripts/setup-connectors.sh
```

### 3. View the Pipeline in Action

Open Kafka UI in your browser:
```
http://localhost:8080
```

Navigate to:
- **Topics** → `oracle.TESTUSER.CUSTOMERS` - See CDC messages
- **Schema Registry** → View Avro schemas
- **Kafka Connect** → Monitor connector status

### 4. Test CDC Operations

Test the CDC pipeline by inserting, updating, and deleting data:

**Insert a new record:**
```bash
docker exec oracle-source bash -c "export ORACLE_HOME=/opt/oracle/product/19c/dbhome_1 && export PATH=\$ORACLE_HOME/bin:\$PATH && sqlplus -S testuser/testuser@//localhost:1521/ORCLPDB1 <<EOF
INSERT INTO CUSTOMERS (ID, NAME, EMAIL, PHONE) VALUES (10, 'Test User', 'test@email.com', '555-9999');
COMMIT;
SELECT ID, NAME, EMAIL FROM CUSTOMERS WHERE ID = 10;
EXIT;
EOF"
```

**Update the record:**
```bash
docker exec oracle-source bash -c "export ORACLE_HOME=/opt/oracle/product/19c/dbhome_1 && export PATH=\$ORACLE_HOME/bin:\$PATH && sqlplus -S testuser/testuser@//localhost:1521/ORCLPDB1 <<EOF
UPDATE CUSTOMERS SET EMAIL = 'updated@email.com' WHERE ID = 10;
COMMIT;
SELECT ID, EMAIL FROM CUSTOMERS WHERE ID = 10;
EXIT;
EOF"
```

**Delete the record:**
```bash
docker exec oracle-source bash -c "export ORACLE_HOME=/opt/oracle/product/19c/dbhome_1 && export PATH=\$ORACLE_HOME/bin:\$PATH && sqlplus -S testuser/testuser@//localhost:1521/ORCLPDB1 <<EOF
DELETE FROM CUSTOMERS WHERE ID = 10;
COMMIT;
SELECT COUNT(*) as REMAINING FROM CUSTOMERS;
EXIT;
EOF"
```

Watch the data flow in real-time:
- Kafka UI → Topics → `oracle.TESTUSER.CUSTOMERS` (see CDC events)
- Postgres → `cdc_target.customers` table (see replicated data)

### 5. Verify Data in Postgres

Check that data has been replicated:

```bash
docker exec postgres-target psql -U postgres -d targetdb -c "SELECT id, name, email, __deleted FROM cdc_target.customers ORDER BY id;"
```

Or connect interactively:
```bash
docker exec -it postgres-target psql -U postgres -d targetdb
```

```sql
-- View all replicated data (including deleted rows)
SELECT id, name, email, __deleted FROM cdc_target.customers ORDER BY id;

-- View only active records (not deleted)
SELECT id, name, email FROM cdc_target.customers WHERE __deleted = false ORDER BY id;

-- View only deleted records
SELECT id, name, email FROM cdc_target.customers WHERE __deleted = true ORDER BY id;

-- Count active records
SELECT COUNT(*) FROM cdc_target.customers WHERE __deleted = false;
```

**Note**: This pipeline uses **soft deletes**. When a row is deleted in Oracle, it remains in Postgres with `__deleted = true`. This preserves audit history.

## Understanding the Data Flow

### Data Evolution: Oracle → Kafka → Postgres

Here's how a single customer record transforms as it moves through the CDC pipeline:

**1. Oracle Source Row:**
```sql
-- Query in Oracle (ORCLPDB1)
SELECT * FROM TESTUSER.CUSTOMERS WHERE ID = 1;

ID  NAME       EMAIL                  PHONE       CREATED_AT                   UPDATED_AT
--- ---------- ---------------------- ----------- ---------------------------- ----------------------------
1   John Doe   john.doe@email.com     555-0101    06-FEB-26 05.24.48.492966 PM 06-FEB-26 05.24.48.492966 PM
```

**2. Avro Message in Kafka Topic (`oracle.TESTUSER.CUSTOMERS`):**

Example UPDATE operation (note the Avro type wrappers):
```json
{
  "before": {
    "Value": {
      "ID": 1,
      "NAME": "John Doe",
      "EMAIL": "john.doe@email.com",
      "PHONE": {
        "string": "555-0101"
      },
      "CREATED_AT": {
        "long": 1707241488492966
      },
      "UPDATED_AT": {
        "long": 1707241488492966
      }
    }
  },
  "after": {
    "Value": {
      "ID": 1,
      "NAME": "John Doe",
      "EMAIL": "updated@email.com",
      "PHONE": {
        "string": "555-0101"
      },
      "CREATED_AT": {
        "long": 1707241488492966
      },
      "UPDATED_AT": {
        "long": 1707241488542000
      }
    }
  },
  "source": {
    "version": "2.5.0.Final",
    "connector": "oracle",
    "name": "oracle",
    "ts_ms": 1707241488543,
    "snapshot": {
      "string": "false"
    },
    "db": "ORCLPDB1",
    "schema": "TESTUSER",
    "table": "CUSTOMERS",
    "txId": {
      "string": "06000200ac020000"
    },
    "scn": {
      "string": "1181444"
    },
    "commit_scn": {
      "string": "1181445"
    },
    "rs_id": {
      "string": "0x000003.0002364b.0010"
    },
    "ssn": {
      "long": 0
    },
    "redo_thread": {
      "int": 1
    },
    "user_name": {
      "string": "TESTUSER"
    }
  },
  "op": "u",
  "ts_ms": {
    "long": 1707241488545
  }
}
```

**Avro Type Wrappers Explained:**
- Nullable fields use union types: `{"string": "value"}` or `{"long": 123456}`
- Required fields appear as plain values: `"ID": 1`, `"NAME": "John Doe"`
- This allows Avro to handle NULL values properly

**3. Postgres Target Row (after UPDATE):**
```sql
-- Query in Postgres (targetdb)
SELECT * FROM cdc_target.customers WHERE id = 1;

id | name     | email                | phone    | created_at                  | updated_at                  | __deleted
---+----------+----------------------+----------+-----------------------------+-----------------------------+-----------
1  | John Doe | updated@email.com    | 555-0101 | 2026-02-06 17:24:48.492966  | 2026-02-06 17:24:48.542000  | false
```

Note: The `email` field was updated and `updated_at` timestamp changed. The Debezium JDBC Sink connector extracts values from the Avro type wrappers and inserts them into Postgres.

**Key Transformations:**
- **Timestamps**: Oracle `TIMESTAMP(6)` → Kafka microseconds (long) → Postgres `TIMESTAMP`
- **Table Name**: Oracle `TESTUSER.CUSTOMERS` → Postgres `cdc_target.customers` (lowercase)
- **Column Names**: Oracle uppercase → Postgres lowercase
- **Soft Deletes**: Postgres adds `__deleted` flag (true/false) instead of removing rows
- **Operation Type**: Debezium adds `op` field (`r`=read, `c`=create, `u`=update, `d`=delete)

### Operation Types and Message Structures

Different CDC operations produce different message structures:

**Snapshot Read (`op: "r"`)** - Initial data capture:
```json
{
  "before": null,
  "after": { "Value": { /* row data */ } },
  "source": { "snapshot": { "string": "true" }, ... },
  "op": "r"
}
```

**Insert (`op: "c"`)** - New row created:
```json
{
  "before": null,
  "after": { "Value": { /* new row data */ } },
  "source": { "snapshot": { "string": "false" }, ... },
  "op": "c"
}
```

**Update (`op: "u"`)** - Row modified:
```json
{
  "before": { "Value": { /* old values */ } },
  "after": { "Value": { /* new values */ } },
  "source": { "snapshot": { "string": "false" }, ... },
  "op": "u"
}
```

**Delete (`op: "d"`)** - Row removed:
```json
{
  "before": { "Value": { /* deleted row data */ } },
  "after": null,
  "source": { "snapshot": { "string": "false" }, ... },
  "op": "d"
}
```

**Postgres after DELETE (soft delete):**
```sql
SELECT id, name, email, __deleted FROM cdc_target.customers WHERE id = 10;

id | name      | email             | __deleted
---+-----------+-------------------+-----------
10 | Test User | test@email.com    | true
```
Row remains in database with `__deleted = true` for audit purposes.

**Key Points:**
- **Snapshot** (`r`) and **Insert** (`c`) have `before: null`
- **Update** (`u`) shows both old and new values
- **Delete** (`d`) has `after: null` and data in `before`
- Nullable fields use Avro union types: `{"string": "value"}` or `{"long": 123}`

### Schema Evolution

The Schema Registry tracks schema versions. View them at:
```
http://localhost:8081/subjects
```


## View Connector Logs

```bash
# Kafka Connect logs
docker logs kafka-connect -f

# Oracle logs
docker logs oracle-source -f

# Postgres logs
docker logs postgres-target -f
```

### Connector Status

```bash
# List all connectors
curl http://localhost:8083/connectors

# Check Oracle source status
curl http://localhost:8083/connectors/oracle-source-connector/status | jq

# Check Postgres sink status
curl http://localhost:8083/connectors/postgres-sink-connector/status | jq
```

### Restart a Connector

```bash
# Restart Oracle source
curl -X POST http://localhost:8083/connectors/oracle-source-connector/restart

# Restart Postgres sink
curl -X POST http://localhost:8083/connectors/postgres-sink-connector/restart
```

### Delete and Recreate Connectors

```bash
# Delete connectors
curl -X DELETE http://localhost:8083/connectors/oracle-source-connector
curl -X DELETE http://localhost:8083/connectors/postgres-sink-connector

# Recreate
./scripts/setup-connectors.sh
```

## Oracle
```bash
docker exec -it oracle-source sqlplus testuser/testuser@XEPDB1
```

## PostgreSQL
```bash
docker exec -it postgres-target psql -U postgres -d targetdb
```

Query the replicated data:
```sql
\dt cdc_target.*
SELECT * FROM cdc_target.customers;
```

## Configuration Details

### Oracle Source Connector

- **Connector**: Debezium Oracle Connector
- **CDC Method**: LogMiner (no additional Oracle licenses required)
- **Tables**: `TESTUSER.CUSTOMERS`
- **Snapshot**: Initial snapshot enabled
- **Format**: Avro with Schema Registry

### Postgres Sink Connector

- **Connector**: Debezium JDBC Sink Connector
- **Mode**: Upsert (based on primary key)
- **Delete handling**: Enabled
- **Transformation**: ExtractNewRecordState (unwraps Debezium envelope)

## Troubleshooting

### Oracle takes too long to start
- Oracle XE typically takes 60-90 seconds on first start
- Check logs: `docker logs oracle-source -f`
- Wait for: "DATABASE IS READY TO USE!"

### ARCHIVELOG not enabled
- ARCHIVELOG is required for LogMiner CDC
- Run after Oracle starts: `./scripts/enable-archivelog.sh`
- Verify: `docker exec oracle-source sqlplus -S / as sysdba <<< 'ARCHIVE LOG LIST; EXIT;'`
- Should show "Database log mode: Archive Mode"

### Connector fails to deploy
- Ensure all services are healthy: `docker-compose ps`
- Check Kafka Connect logs: `docker logs kafka-connect -f`
- Verify connectors can reach databases

### No messages in Kafka topic
- Check connector status: `curl http://localhost:8083/connectors/oracle-source-connector/status`
- Verify Oracle supplemental logging is enabled
- Check if snapshot completed: Look for `snapshot.completed` in logs

### Data not appearing in Postgres
- Check sink connector status
- Verify topic exists: `docker exec kafka-broker kafka-topics --list --bootstrap-server localhost:9092`
- Check for consumer lag in Kafka UI
- Verify table exists in Postgres

### Schema Registry errors
- Ensure Schema Registry is running: `curl http://localhost:8081/subjects`
- Check connector configurations have correct Schema Registry URL

## Cleanup

### Stop all services
```bash
docker-compose down
```

### Stop and remove volumes (complete reset)
```bash
docker-compose down -v
```

### Remove only Kafka data (reset topics/schemas)
```bash
docker-compose down
docker volume rm oracle-to-postgres-kafka-cdc_kafka-data
docker-compose up -d
```

## License

This is an example project for educational purposes.


