\getenv reader_password DB_PASSWORD
CREATE ROLE analytics_reader LOGIN PASSWORD :'reader_password';
GRANT USAGE ON SCHEMA public TO analytics_reader;
GRANT SELECT ON users, tokens TO analytics_reader;
