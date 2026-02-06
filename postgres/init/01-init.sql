-- Create target schema
CREATE SCHEMA IF NOT EXISTS cdc_target;

-- Create CUSTOMERS table matching Oracle structure
CREATE TABLE IF NOT EXISTS cdc_target.customers (
    id BIGINT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    created_at TIMESTAMP,
    updated_at TIMESTAMP
);

-- Create index on email for faster lookups
CREATE INDEX idx_customers_email ON cdc_target.customers(email);

-- Display confirmation
SELECT 'PostgreSQL target schema created successfully!' AS status;
