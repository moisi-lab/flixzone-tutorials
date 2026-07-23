-- Create Homer user and databases
CREATE USER homer WITH PASSWORD 'YOUR_HOMER_DB_PASSWORD';
CREATE DATABASE homer_data OWNER homer;
CREATE DATABASE homer_config OWNER homer;
GRANT ALL PRIVILEGES ON DATABASE homer_data TO homer;
GRANT ALL PRIVILEGES ON DATABASE homer_config TO homer;
