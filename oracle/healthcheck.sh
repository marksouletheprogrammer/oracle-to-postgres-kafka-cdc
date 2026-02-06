#!/bin/bash
export ORACLE_HOME=/opt/oracle/product/19c/dbhome_1
export ORACLE_SID=ORCLCDB
export PATH=$ORACLE_HOME/bin:$PATH

# Check if database is open
$ORACLE_HOME/bin/sqlplus -s / as sysdba <<EOF
whenever sqlerror exit 1
set pagesize 0 feedback off verify off heading off echo off
select 'OK' from dual;
exit;
EOF
