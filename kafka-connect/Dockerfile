FROM confluentinc/cp-kafka-connect:7.6.0

USER root

# Create plugin directory
RUN mkdir -p /usr/share/confluent-hub-components

# Download and install Debezium Oracle Connector
RUN curl -L https://repo1.maven.org/maven2/io/debezium/debezium-connector-oracle/2.5.0.Final/debezium-connector-oracle-2.5.0.Final-plugin.tar.gz | \
    tar -xz -C /usr/share/confluent-hub-components/

# Download and install Debezium JDBC Connector (for Postgres sink)
RUN curl -L https://repo1.maven.org/maven2/io/debezium/debezium-connector-jdbc/2.5.0.Final/debezium-connector-jdbc-2.5.0.Final-plugin.tar.gz | \
    tar -xz -C /usr/share/confluent-hub-components/

# Download Oracle JDBC driver (required for Oracle connector)
RUN curl -o /usr/share/confluent-hub-components/debezium-connector-oracle/ojdbc8.jar \
    https://repo1.maven.org/maven2/com/oracle/database/jdbc/ojdbc8/21.9.0.0/ojdbc8-21.9.0.0.jar

# Download PostgreSQL JDBC driver
RUN curl -o /usr/share/confluent-hub-components/debezium-connector-jdbc/postgresql.jar \
    https://jdbc.postgresql.org/download/postgresql-42.7.1.jar

# Fix permissions
RUN chown -R appuser:appuser /usr/share/confluent-hub-components

USER appuser
