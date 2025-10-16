# Snowflake Data Profiler UDFs

Python-based User-Defined Functions for secure data profiling in Snowflake. These procedures enable data analysis without requiring direct table access permissions.

## Architecture

These UDFs implement a secure profiling pattern where:
- UDFs are created with a role that has broad read access
- Users are granted execution permissions only
- Data profiling happens with elevated privileges in a controlled manner

### Available Procedures

#### 1. `get_table_row_count(FULLY_QUALIFIED_TABLE_NAME varchar)`
Returns the row count for a specified table.

**Usage:**
```sql
CALL YOUR_DATABASE.YOUR_SCHEMA.get_table_row_count('DATABASE.SCHEMA.TABLE');
```

**Note**: Replace `YOUR_DATABASE.YOUR_SCHEMA` with your actual deployment location.

**Returns:**
Directly returns the row count as a number, or an error message string if the operation fails.

#### 2. `get_table_metadata(FULLY_QUALIFIED_TABLE_NAME varchar)`
Returns comprehensive table and column metadata including data types, constraints, and table information. Uses `IDENTIFIER()` function for proper column name handling.

**Usage:**
```sql
CALL YOUR_DATABASE.YOUR_SCHEMA.get_table_metadata('DATABASE.SCHEMA.TABLE');
```

**Returns:**
```json
{
  "success": true,
  "error": null,
  "table_name": "DATABASE.SCHEMA.TABLE",
  "columns": [
    {
      "column_name": "id",
      "ordinal_position": 1,
      "data_type": "NUMBER",
      "character_maximum_length": null,
      "numeric_scale": 0,
      "numeric_precision": 38,
      "is_nullable": "NO",
      "column_default": null,
      "column_comment": null,
      "quote_identified": false
    }
  ],
  "table_info": {
    "table_type": "BASE TABLE",
    "last_altered": "2023-09-23T10:30:00.000Z",
    "days_since_last_altered": 0,
    "created": "2023-09-20T15:45:00.000Z",
    "table_comment": null
  }
}
```

#### 3. `get_table_data_profile(FULLY_QUALIFIED_TABLE_NAME varchar)`
Returns null counts, distinct counts, and other statistical information for all columns in JSON format. Handles different data types appropriately (string vs non-string types for empty value detection).

**Usage:**
```sql
CALL YOUR_DATABASE.YOUR_SCHEMA.get_table_data_profile('DATABASE.SCHEMA.TABLE');
```

**Returns JSON with the following structure:**
```json
{
  "success": true,
  "error": null,
  "table_name": "DATABASE.SCHEMA.TABLE",
  "row_count": 1000,
  "column_profiles": [
    {
      "column_name": "id",
      "data_type": "NUMBER",
      "ordinal_position": 1,
      "not_null_count": 1000,
      "null_count": 0,
      "null_rate": 0.0,
      "distinct_count": 1000,
      "distinct_rate": 1.0,
      "is_unique": true,
      "is_not_null": true
    },
    {
      "column_name": "name",
      "data_type": "TEXT",
      "ordinal_position": 2,
      "not_null_count": 950,
      "null_count": 50,
      "null_rate": 0.05,
      "distinct_count": 847,
      "distinct_rate": 0.89,
      "is_unique": false,
      "is_not_null": false
    }
  ]
}
```

#### 4. `get_column_distinct_values(FULLY_QUALIFIED_TABLE_NAME varchar, COLUMN_NAME varchar)`
Returns distinct values for a column, but only if there are 5 or fewer distinct values. Uses case-insensitive column name matching and handles different data types appropriately.

**Usage:**
```sql
CALL YOUR_DATABASE.YOUR_SCHEMA.get_column_distinct_values('DATABASE.SCHEMA.TABLE', 'status');
```

**Returns:**
```json
{
  "success": true,
  "error": null,
  "table_name": "DATABASE.SCHEMA.TABLE",
  "column_name": "STATUS",
  "distinct_count": 3,
  "distinct_values": ["active", "inactive", "pending"],
  "values_returned": true,
  "reason_not_returned": null
}
```

*Note: The returned `column_name` reflects the actual column name as stored in the database, which may differ in case from the input parameter.*

#### 5. `guess_table_primary_key(FULLY_QUALIFIED_TABLE_NAME varchar)`
Analyzes table structure to suggest single-column or multi-column primary keys. Uses sophisticated logic to handle different data types and identify unique column combinations.

**Usage:**
```sql
CALL YOUR_DATABASE.YOUR_SCHEMA.guess_table_primary_key('DATABASE.SCHEMA.TABLE');
```

**Returns:**
```json
{
  "success": true,
  "error": null,
  "table_name": "DATABASE.SCHEMA.TABLE",
  "row_count": 1000,
  "single_column_primary_key": "id",
  "multi_column_primary_key": [],
  "primary_key_confidence": "high",
  "candidate_columns": ["id"],
  "analysis_notes": {
    "total_columns": 5,
    "single_column_candidates": 1,
    "has_multi_column_option": false
  }
}
```

## Setup Instructions

### 1. Choose Your Deployment Location
Decide where to deploy the UDFs (database and schema). Update the `create or replace procedure` statements in each UDF file to use your chosen location.

### 2. Create Security Roles
Create roles following the principle of least privilege:
```sql
-- Create a role with read access to your data (used by UDFs)
CREATE ROLE PROFILER_ENGINE_ROLE;
GRANT SELECT ON ALL TABLES IN DATABASE YOUR_DATA_DATABASE TO ROLE PROFILER_ENGINE_ROLE;

-- Create a role for users who can run profiling (limited permissions)
CREATE ROLE PROFILER_USER_ROLE;
```

### 3. Deploy the UDFs
Execute each UDF creation script while using the elevated role:
```sql
USE ROLE PROFILER_ENGINE_ROLE;
-- Execute each .sql file in this directory
```

### 4. Grant Execution Permissions
```sql
-- Grant usage on the UDFs to the user role
GRANT USAGE ON PROCEDURE YOUR_DATABASE.YOUR_SCHEMA.get_table_row_count(VARCHAR) TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON PROCEDURE YOUR_DATABASE.YOUR_SCHEMA.get_table_metadata(VARCHAR) TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON PROCEDURE YOUR_DATABASE.YOUR_SCHEMA.get_table_data_profile(VARCHAR) TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON PROCEDURE YOUR_DATABASE.YOUR_SCHEMA.get_column_distinct_values(VARCHAR, VARCHAR) TO ROLE PROFILER_USER_ROLE;
GRANT USAGE ON PROCEDURE YOUR_DATABASE.YOUR_SCHEMA.guess_table_primary_key(VARCHAR) TO ROLE PROFILER_USER_ROLE;

-- Grant the user role to users who need profiling access
GRANT ROLE PROFILER_USER_ROLE TO USER your_username;
```

## Example Workflow

```sql
-- Switch to the profiler user role
USE ROLE PROFILER_USER_ROLE;

-- Check table row count
CALL YOUR_DATABASE.YOUR_SCHEMA.get_table_row_count('mydb.myschema.mytable');

-- Get full table metadata
CALL YOUR_DATABASE.YOUR_SCHEMA.get_table_metadata('mydb.myschema.mytable');

-- Get data profile for all columns (returns JSON with column_profiles array)
CALL YOUR_DATABASE.YOUR_SCHEMA.get_table_data_profile('mydb.myschema.mytable');

-- Check distinct values for a specific column (case-insensitive column matching)
CALL YOUR_DATABASE.YOUR_SCHEMA.get_column_distinct_values('mydb.myschema.mytable', 'status_column');

-- Guess primary key
CALL YOUR_DATABASE.YOUR_SCHEMA.guess_table_primary_key('mydb.myschema.mytable');
```

## Security Model

- **Engine Role**: Has broad read access to data but cannot be used directly by users
- **User Role**: Can only execute UDFs, cannot directly query tables
- **UDFs execute as OWNER**: This allows them to use the elevated privileges while limiting user access
- **Input Validation**: All functions validate input parameters and return structured error information
- **Principle of Least Privilege**: Users get only execution permissions, not data access

## Error Handling

All UDFs return consistent error structures:
```json
{
  "success": false,
  "error": "Description of what went wrong",
  "table_name": "DATABASE.SCHEMA.TABLE",
  // ... other function-specific fields set to null/empty values
}
```

## Key Features

1. **Python-based procedures**: All procedures are implemented in Python using Snowpark for consistency and maintainability
2. **Robust column name handling**: Uses Snowflake's `IDENTIFIER()` function for proper handling of case-sensitive, special character, and reserved word column names
3. **Data type awareness**: Handles different data types appropriately (e.g., avoids empty string comparisons on timestamp columns)
4. **Case-insensitive column matching**: Procedures can find columns regardless of case differences in input vs actual column names
5. **JSON output**: All results are structured as JSON VARIANT objects for easy parsing
6. **Comprehensive error handling**: Robust error reporting and input validation with consistent error response format
7. **Security model**: Role-based access control with elevated privileges only for procedure execution

## Technical Implementation Notes

- **IDENTIFIER() function**: Used throughout for safe dynamic column referencing
- **Data type-specific logic**: String types check for both NULL and empty strings; non-string types only check for NULL
- **F-string safety**: Avoids backslash issues in f-strings by pre-building complex expressions
- **Consistent return format**: All procedures return JSON with `success`, `error`, and relevant data fields

This implementation provides the core functionality of the Python SnowflakeTable class while maintaining security through role-based access control and stored procedure privileges.