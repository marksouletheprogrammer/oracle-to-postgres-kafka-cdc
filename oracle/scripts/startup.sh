#!/bin/bash
set -e

echo "============================================"
echo "Oracle Database 19c ARM64 Startup"
echo "============================================"

# Set environment
export ORACLE_BASE=/opt/oracle
export ORACLE_HOME=/opt/oracle/product/19c/dbhome_1
export ORACLE_SID=ORCLCDB
export PATH=$ORACLE_HOME/bin:$PATH

# Start listener
echo "Starting listener..."
lsnrctl start

# Check if database exists
if [ ! -d "/opt/oracle/oradata/ORCLCDB" ]; then
    echo "Database does not exist. Creating new database..."
    
    # Create database
    dbca -silent -createDatabase \
        -templateName General_Purpose.dbc \
        -gdbname ORCLCDB \
        -sid ORCLCDB \
        -responseFile NO_VALUE \
        -characterSet AL32UTF8 \
        -sysPassword ${ORACLE_PWD:-oracle123} \
        -systemPassword ${ORACLE_PWD:-oracle123} \
        -createAsContainerDatabase true \
        -numberOfPDBs 1 \
        -pdbName ORCLPDB1 \
        -pdbAdminPassword ${ORACLE_PWD:-oracle123} \
        -databaseType MULTIPURPOSE \
        -memoryMgmtType auto_sga \
        -totalMemory 2048 \
        -storageType FS \
        -datafileDestination "/opt/oracle/oradata" \
        -redoLogFileSize 100 \
        -emConfiguration NONE \
        -ignorePreReqs
    
    echo "Database created successfully!"
    
    # Move SPFILE to data directory for persistence
    echo "Moving SPFILE to data directory..."
    if [ -f "$ORACLE_HOME/dbs/spfileORCLCDB.ora" ]; then
        mv "$ORACLE_HOME/dbs/spfileORCLCDB.ora" "/opt/oracle/oradata/ORCLCDB/spfileORCLCDB.ora"
        echo "SPFILE='${ORACLE_BASE}/oradata/ORCLCDB/spfileORCLCDB.ora'" > $ORACLE_HOME/dbs/initORCLCDB.ora
        echo "SPFILE moved to: /opt/oracle/oradata/ORCLCDB/spfileORCLCDB.ora"
    fi
    
    # Enable ARCHIVELOG mode (required for CDC)
    echo "Enabling ARCHIVELOG mode..."
    sqlplus / as sysdba <<EOF
SHUTDOWN IMMEDIATE;
STARTUP MOUNT;
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;
ALTER PLUGGABLE DATABASE ORCLPDB1 OPEN;
exit;
EOF
    
    # Run initialization scripts
    echo "============================================"
    echo "Running initialization scripts..."
    echo "============================================"
    if [ -d "/opt/oracle/scripts/startup" ]; then
        for f in /opt/oracle/scripts/startup/*.sql; do
            if [ -f "$f" ]; then
                echo "Executing: $f"
                sqlplus -s / as sysdba @"$f" || {
                    echo "ERROR: Failed to execute $f"
                    exit 1
                }
                echo "✓ Successfully executed: $f"
            fi
        done
        echo "✓ All initialization scripts completed"
    else
        echo "WARNING: No /opt/oracle/scripts/startup directory found"
    fi
    echo "============================================"
    
    # Save PDB state
    sqlplus / as sysdba <<EOF
alter pluggable database ORCLPDB1 save state;
exit;
EOF
    
else
    echo "Database already exists. Starting..."
    
    # Find SPFILE in data directory first
    SPFILE_DATA="/opt/oracle/oradata/ORCLCDB/spfileORCLCDB.ora"
    SPFILE_DBS="$ORACLE_HOME/dbs/spfileORCLCDB.ora"
    
    if [ -f "$SPFILE_DATA" ]; then
        echo "Found SPFILE at: $SPFILE_DATA"
        echo "SPFILE='$SPFILE_DATA'" > $ORACLE_HOME/dbs/initORCLCDB.ora
    elif [ -f "$SPFILE_DBS" ]; then
        echo "Found SPFILE at: $SPFILE_DBS"
        # Move it to data directory for persistence
        mv "$SPFILE_DBS" "$SPFILE_DATA"
        echo "SPFILE='$SPFILE_DATA'" > $ORACLE_HOME/dbs/initORCLCDB.ora
        echo "Moved SPFILE to data directory"
    else
        echo "WARNING: No SPFILE found. Database may not start correctly."
        echo "Creating basic init file..."
        cat > $ORACLE_HOME/dbs/initORCLCDB.ora <<INITEOF
db_name='ORCLCDB'
memory_target=2G
processes=300
audit_file_dest='/opt/oracle/admin/ORCLCDB/adump'
audit_trail='db'
db_block_size=8192
db_domain=''
db_recovery_file_dest='/opt/oracle/fast_recovery_area'
db_recovery_file_dest_size=2G
diagnostic_dest='/opt/oracle'
dispatchers='(PROTOCOL=TCP) (SERVICE=ORCLCDBXDB)'
open_cursors=300
remote_login_passwordfile='EXCLUSIVE'
undo_tablespace='UNDOTBS1'
control_files=('/opt/oracle/oradata/ORCLCDB/control01.ctl','/opt/oracle/oradata/ORCLCDB/control02.ctl')
INITEOF
    fi
    
    sqlplus / as sysdba <<EOF
startup;
alter pluggable database all open;
exit;
EOF
fi

echo "============================================"
echo "DATABASE IS READY TO USE!"
echo "============================================"
echo "Connect with: sqlplus sys/${ORACLE_PWD:-oracle123}@//localhost:1521/ORCLCDB as sysdba"
echo "Connect to PDB: sqlplus sys/${ORACLE_PWD:-oracle123}@//localhost:1521/ORCLPDB1 as sysdba"

# Keep container running - wait for alert log to exist first
ALERT_LOG="$ORACLE_BASE/diag/rdbms/orclcdb/ORCLCDB/trace/alert_ORCLCDB.log"
echo "Waiting for alert log to be created..."
for i in {1..30}; do
    if [ -f "$ALERT_LOG" ]; then
        echo "Alert log found, tailing..."
        tail -f "$ALERT_LOG"
        exit 0
    fi
    sleep 2
done

echo "Alert log not found after 60 seconds, keeping container alive..."
# If alert log never appears, just sleep forever to keep container running
tail -f /dev/null
