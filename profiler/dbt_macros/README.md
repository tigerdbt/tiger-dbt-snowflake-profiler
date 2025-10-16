# DBT Profiler Macros

This directory contains dbt macros that interface with the Snowflake data profiling UDFs.

## Overview

These are **Snowflake-specific** macros that call the profiling UDFs you've deployed in your Snowflake environment. Each macro executes the corresponding UDF and logs the results to the dbt log for easy inspection during development and debugging.

**Note**: Before using these macros, you'll need to:
1. Deploy the UDFs from the `/UDFs` directory to your Snowflake environment
2. Update the database and schema references in the macro files to match your deployment

> 💡 **Quick Configuration**: Replace `YOUR_DATABASE.YOUR_SCHEMA` in each macro file with your actual UDF location (e.g., `ANALYTICS_UTILS.PROFILER`).

## Available Macros

- **`get_column_distinct_values`** - Get distinct values for a specific column in a table
- **`get_table_data_profile`** - Get comprehensive data profiling information for a table
- **`get_table_metadata`** - Get metadata information about a table structure
- **`get_table_row_count`** - Get the total row count for a table
- **`guess_table_primary_key`** - Analyze a table and guess the most likely primary key column(s)
- **`resolve_table_location`** - Helper macro to intelligently resolve database and schema from dbt node information

## Intelligent Schema Resolution

All profiler macros include **intelligent schema resolution**. When `database` or `schema` parameters are not provided, the macros will:

1. **Check dbt graph**: Search for the table name in your dbt project's models to automatically resolve the correct database and schema
2. **Fallback gracefully**: Use provided parameters or target defaults if the table is not found in the dbt graph

This makes the macros much more convenient when working with dbt models, as you often don't need to specify the schema explicitly.

## Usage

All macros accept a `table` parameter and optional `database` and `schema` parameters:

```sql
-- Smart resolution - automatically finds schema for dbt models
{{ get_table_row_count('my_model') }}

-- Works with any table name, falls back to current target schema
{{ get_table_row_count('external_table') }}

-- Explicit database and schema (traditional usage)
{{ get_table_data_profile('my_table', 'my_database', 'my_schema') }}

-- Mixed usage - finds database from dbt, uses provided schema
{{ get_table_metadata('my_model', schema='custom_schema') }}

-- Column-specific macro with smart resolution
{{ get_column_distinct_values('my_model', 'my_column') }}
```

## Dependencies

These macros require:
- Snowflake database connection
- Deployed profiler UDFs (see `/UDFs` directory)
- Appropriate execution permissions on the UDFs

## Setup

1. **Deploy UDFs**: First deploy the UDFs from the `/UDFs` directory to your Snowflake environment
2. **Update References**: Modify the macro files to reference your deployed UDF locations
3. **Grant Permissions**: Ensure your dbt execution role has access to call the UDFs