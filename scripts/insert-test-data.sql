-- Connect as: docker exec -it oracle-source sqlplus testuser/testuser@ORCLPDB1

-- Insert new customers
INSERT INTO CUSTOMERS (ID, NAME, EMAIL, PHONE) 
VALUES (4, 'Alice Williams', 'alice.williams@email.com', '555-0104');

INSERT INTO CUSTOMERS (ID, NAME, EMAIL, PHONE) 
VALUES (5, 'Charlie Brown', 'charlie.brown@email.com', '555-0105');

COMMIT;

-- Update existing customer
UPDATE CUSTOMERS 
SET EMAIL = 'john.doe.updated@email.com', UPDATED_AT = CURRENT_TIMESTAMP 
WHERE ID = 1;

UPDATE CUSTOMERS 
SET PHONE = '555-9999', UPDATED_AT = CURRENT_TIMESTAMP 
WHERE ID = 2;

COMMIT;

-- Delete a customer
DELETE FROM CUSTOMERS WHERE ID = 3;

COMMIT;

-- Display current data
SELECT 'Current Customer Data:' AS INFO FROM DUAL;
SELECT * FROM CUSTOMERS ORDER BY ID;
