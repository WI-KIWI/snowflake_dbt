-- =====================================================================
-- One-time setup for the dbt project. Run as ACCOUNTADMIN in Snowsight
-- AFTER `snow dcm deploy` in snowflake_dcm (which creates TECH_ROLE__DBT and DBT_WH).
-- =====================================================================
USE ROLE ACCOUNTADMIN;

-- 1. Service user for dbt, key-pair auth
CREATE USER IF NOT EXISTS TECH_USER__DBT
  TYPE              = SERVICE
  DEFAULT_ROLE      = TECH_ROLE__DBT
  DEFAULT_WAREHOUSE = DBT_WH
  RSA_PUBLIC_KEY    = '<PASTE_PUBLIC_KEY_BODY_HERE>'  -- body of snowflake_trial_dbt_rsa_key.pub without BEGIN/END lines
  COMMENT           = 'dbt service user';
GRANT ROLE TECH_ROLE__DBT TO USER TECH_USER__DBT;

-- 2. Read access to the Snowflake Marketplace share (an imported database).
--    Get the listing first; the database name below is the one chosen when
--    the listing was added to the account.
GRANT IMPORTED PRIVILEGES
  ON DATABASE CREDITDEBIT_TRANSACTIONS_FAST_FOOD_AND_QUICK_SERVICE_RESTAURANTS
  TO ROLE TECH_ROLE__DBT;

-- Optional: let your own login use the role too
-- GRANT ROLE TECH_ROLE__DBT TO USER <your_username>;
