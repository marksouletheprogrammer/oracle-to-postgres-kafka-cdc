FROM oraclelinux:8-slim

# Build argument for Oracle installer filename (ARM64 or x86_64)
ARG ORACLE_INSTALLER=LINUX.ARM64_1919000_db_home.zip

# Environment variables
ENV ORACLE_BASE=/opt/oracle \
    ORACLE_HOME=/opt/oracle/product/19c/dbhome_1 \
    ORACLE_SID=ORCLCDB \
    PATH=/opt/oracle/product/19c/dbhome_1/bin:$PATH \
    CLASSPATH=/opt/oracle/product/19c/dbhome_1/jlib:/opt/oracle/product/19c/dbhome_1/rdbms/jlib \
    LD_LIBRARY_PATH=/opt/oracle/product/19c/dbhome_1/lib:/usr/lib \
    ORACLE_CHARACTERSET=AL32UTF8

# Install dependencies
RUN microdnf install -y \
    oracle-database-preinstall-19c \
    openssl \
    tar \
    unzip \
    && microdnf clean all

# Create Oracle user directories
RUN mkdir -p /opt/oracle/oradata && \
    mkdir -p /opt/oracle/scripts/setup && \
    mkdir -p /opt/oracle/scripts/startup && \
    mkdir -p $ORACLE_HOME && \
    chown -R oracle:oinstall /opt/oracle && \
    chmod -R 775 /opt/oracle

# Copy Oracle 19c installation files (filename from build arg)
COPY --chown=oracle:oinstall ${ORACLE_INSTALLER} /tmp/oracle_installer.zip

# Switch to oracle user
USER oracle

# Install Oracle Database
WORKDIR $ORACLE_HOME
RUN unzip -q /tmp/oracle_installer.zip && \
    rm /tmp/oracle_installer.zip

RUN ./runInstaller -ignorePrereq -waitforcompletion -silent \
        -responseFile $ORACLE_HOME/install/response/db_install.rsp \
        oracle.install.option=INSTALL_DB_SWONLY \
        UNIX_GROUP_NAME=oinstall \
        INVENTORY_LOCATION=/opt/oracle/oraInventory \
        ORACLE_HOME=$ORACLE_HOME \
        ORACLE_BASE=$ORACLE_BASE \
        oracle.install.db.InstallEdition=EE \
        oracle.install.db.OSDBA_GROUP=dba \
        oracle.install.db.OSOPER_GROUP=oper \
        oracle.install.db.OSBACKUPDBA_GROUP=backupdba \
        oracle.install.db.OSDGDBA_GROUP=dgdba \
        oracle.install.db.OSKMDBA_GROUP=kmdba \
        oracle.install.db.OSRACDBA_GROUP=racdba \
        SECURITY_UPDATES_VIA_MYORACLESUPPORT=false \
        DECLINE_SECURITY_UPDATES=true || [ $? -eq 6 ]

# Run root scripts as root
USER root
RUN /opt/oracle/oraInventory/orainstRoot.sh && \
    /opt/oracle/product/19c/dbhome_1/root.sh

# Copy setup scripts
COPY --chown=oracle:oinstall scripts/ /opt/oracle/scripts/
RUN chmod +x /opt/oracle/scripts/startup.sh

# Back to oracle user
USER oracle

# Healthcheck script
COPY --chown=oracle:oinstall healthcheck.sh /home/oracle/
RUN chmod +x /home/oracle/healthcheck.sh

# Expose ports
EXPOSE 1521 5500

VOLUME ["/opt/oracle/oradata"]

# Start script
CMD ["/opt/oracle/scripts/startup.sh"]
