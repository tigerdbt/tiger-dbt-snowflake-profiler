# Setup Guide for DBT Snowflake Data Profiler

This guide will walk you through setting up the DBT Snowflake Data Profiler in your environment.

## Prerequisites

- Snowflake account with appropriate privileges
- dbt project (for macro integration)
- Python 3.11+ support in Snowflake

## Step 1: Plan Your Deployment

### Choose Your Database and Schema
Decide where you want to deploy the profiler UDFs. We recommend:
- **Database**: A utility or shared database (e.g., `ANALYTICS_UTILS`, `SHARED_FUNCTIONS`)
- **Schema**: A dedicated schema (e.g., `PROFILER`, `DATA_PROFILING`)

Example: `ANALYTICS_UTILS.PROFILER`

### Role Strategy
You'll need two types of roles:
1. **Engine Role**: Has read access to your data (used by UDFs)
2. **User Role**: Can execute UDFs only (granted to users/applications)

## Step 2: Create Security Roles

```sql
-- Create the engine role (has broad read access)
USE ROLE SYSADMIN;
CREATE ROLE PROFILER_ENGINE_ROLE COMMENT = 'Role for profiler UDFs with read access';

-- Grant read access to your data databases
GRANT USAGE ON DATABASE YOUR_DATA_DATABASE TO ROLE PROFILER_ENGINE_ROLE;
GRANT USAGE ON ALL SCHEMAS IN DATABASE YOUR_DATA_DATABASE TO ROLE PROFILER_ENGINE_ROLE;
GRANT SELECT ON ALL TABLES IN DATABASE YOUR_DATA_DATABASE TO ROLE PROFILER_ENGINE_ROLE;
GRANT SELECT ON ALL VIEWS IN DATABASE YOUR_DATA_DATABASE TO ROLE PROFILER_ENGINE_ROLE;

-- Grant access to future objects
GRANT SELECT ON FUTURE TABLES IN DATABASE YOUR_DATA_DATABASE TO ROLE PROFILER_ENGINE_ROLE;
GRANT SELECT ON FUTURE VIEWS IN DATABASE YOUR_DATA_DATABASE TO ROLE PROFILER_ENGINE_ROLE;

-- Create the user role (limited access)
CREATE ROLE PROFILER_USER_ROLE COMMENT = 'Role for executing profiler UDFs';

-- Grant the engine role to users who will deploy UDFs (typically DBAs or admins)
GRANT ROLE PROFILER_ENGINE_ROLE TO USER your_admin_user;
```

## Step 3: Prepare Your Database

```sql
-- Create the database and schema for the UDFs
USE ROLE SYSADMIN;
CREATE DATABASE IF NOT EXISTS ANALYTICS_UTILS;
CREATE SCHEMA IF NOT EXISTS ANALYTICS_UTILS.PROFILER;

-- Grant necessary permissions to your engine role
GRANT USAGE ON DATABASE ANALYTICS_UTILS TO ROLE PROFILER_ENGINE_ROLE;
GRANT USAGE ON SCHEMA ANALYTICS_UTILS.PROFILER TO ROLE PROFILER_ENGINE_ROLE;
GRANT CREATE PROCEDURE ON SCHEMA ANALYTICS_UTILS.PROFILER TO ROLE PROFILER_ENGINE_ROLE;
```

## Step 4: Update the UDF Files

Before deploying, update each UDF file in the `/UDFs` directory:

1. Replace `YOUR_DATABASE.YOUR_SCHEMA` with your chosen location (e.g., `ANALYTICS_UTILS.PROFILER`)
2. Replace `YOUR_ELEVATED_ROLE` with your engine role name (e.g., `PROFILER_ENGINE_ROLE`)

Example changes:
```sql
-- Before
use role YOUR_ELEVATED_ROLE;
create or replace procedure YOUR_DATABASE.YOUR_SCHEMA.get_table_metadata(...)

-- After  
use role PROFILER_ENGINE_ROLE;
create or replace procedure ANALYTICS_UTILS.PROFILER.get_table_metadata(...)
```

## Step 5: Deploy the UDFs

Execute each UDF file while using the engine role:

```sql
USE ROLE PROFILER_ENGINE_ROLE;

-- Deploy each UDF (execute the .sql files in order)
-- 1. get_table_row_count.sql
-- 2. get_table_metadata.sql
-- 3. get_table_data_profile.sql
-- 4. get_column_distinct_values.sql
-- 5. guess_table_primary_key.sql
```

## Step 6: Grant Execution Permissions

```sql
-- Grant usage on the UDF schema to the user role
GRANT USAGE ON DATABASE ANALYTICS_UTILS TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON SCHEMA ANALYTICS_UTILS.PROFILER TO ROLE PROFILER_USER_ROLE;

-- Grant execution permissions on each UDF
GRANT USAGE ON PROCEDURE ANALYTICS_UTILS.PROFILER.get_table_row_count(VARCHAR) TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON PROCEDURE ANALYTICS_UTILS.PROFILER.get_table_metadata(VARCHAR) TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON PROCEDURE ANALYTICS_UTILS.PROFILER.get_table_data_profile(VARCHAR) TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON PROCEDURE ANALYTICS_UTILS.PROFILER.get_column_distinct_values(VARCHAR, VARCHAR) TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON PROCEDURE ANALYTICS_UTILS.PROFILER.guess_table_primary_key(VARCHAR) TO ROLE PROFILER_USER_ROLE;

-- Grant the user role to users/applications that need profiling access
GRANT ROLE PROFILER_USER_ROLE TO USER your_username;
GRANT ROLE PROFILER_USER_ROLE TO USER your_service_account;
```

## Step 7: Configure dbt Macros (Optional)

If you want to use the dbt macros:

1. Copy the macro files from `/dbt_macros` to your dbt project's `macros/` directory
2. Update each macro file to reference your deployed UDF location:

```sql
-- Before
call YOUR_DATABASE.YOUR_SCHEMA.get_table_metadata('{{ full_table_name }}')

-- After
call ANALYTICS_UTILS.PROFILER.get_table_metadata('{{ full_table_name }}')
```

## Step 8: Test Your Setup

```sql
USE ROLE PROFILER_USER_ROLE;

-- Test with a simple table
CALL ANALYTICS_UTILS.PROFILER.get_table_row_count('YOUR_DATABASE.YOUR_SCHEMA.YOUR_TABLE');

-- Test metadata retrieval
CALL ANALYTICS_UTILS.PROFILER.get_table_metadata('YOUR_DATABASE.YOUR_SCHEMA.YOUR_TABLE');
```

## Troubleshooting

### Common Issues

1. **Permission Denied**: Ensure the engine role has read access to your data
2. **UDF Not Found**: Check the database/schema names in your calls
3. **Invalid Table Name**: Use fully qualified names: `DATABASE.SCHEMA.TABLE`

### Security Validation

Verify the security model is working:
```sql
-- This should work (UDF execution)
USE ROLE PROFILER_USER_ROLE;
CALL ANALYTICS_UTILS.PROFILER.get_table_row_count('DATABASE.SCHEMA.TABLE');

-- This should fail (direct table access)
USE ROLE PROFILER_USER_ROLE;
SELECT COUNT(*) FROM DATABASE.SCHEMA.TABLE; -- Should get permission denied
```

## Maintenance

### Adding New Data Sources
When adding new databases or schemas to profile:
```sql
USE ROLE SYSADMIN;
GRANT USAGE ON DATABASE NEW_DATABASE TO ROLE PROFILER_ENGINE_ROLE;
GRANT USAGE ON ALL SCHEMAS IN DATABASE NEW_DATABASE TO ROLE PROFILER_ENGINE_ROLE;
GRANT SELECT ON ALL TABLES IN DATABASE NEW_DATABASE TO ROLE PROFILER_ENGINE_ROLE;
GRANT SELECT ON FUTURE TABLES IN DATABASE NEW_DATABASE TO ROLE PROFILER_ENGINE_ROLE;
```

### Updating UDFs
To update UDF code, use the engine role and re-run the UDF creation scripts.

## Advanced Configuration

### Custom Role Names
If you use different role names, update all references consistently across:
- UDF files (the `use role` statements)
- Grant statements
- Documentation

### Multiple Profiler Deployments
You can deploy multiple instances for different environments:
- `PROD_ANALYTICS.PROFILER` for production data
- `DEV_ANALYTICS.PROFILER` for development data

Each would have its own engine role with appropriate data access.

---

**Need Help?** Check the main README.md for additional information and examples.