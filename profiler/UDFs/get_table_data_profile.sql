use role sysadmin;
-- Update this line to use your elevated role that has read access to your data
create or replace procedure YOUR_DATABASE.YOUR_SCHEMA.get_table_data_profile(FULLY_QUALIFIED_TABLE_NAME varchar)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'get_table_data_profile_handler'
AS
$$
def get_table_data_profile_handler(session, fully_qualified_table_name):
    """
    Gets comprehensive data profile for all columns in a table including:
    - Row count
    - Null counts and rates
    - Distinct counts and rates
    - Uniqueness indicators
    """
    try:
        # Validate table name format (should be DATABASE.SCHEMA.TABLE)
        table_parts = fully_qualified_table_name.split('.')
        if len(table_parts) != 3:
            return {
                "success": False,
                "error": "Table name must be in format DATABASE.SCHEMA.TABLE",
                "table_name": fully_qualified_table_name,
                "row_count": 0,
                "column_profiles": []
            }
        
        database = table_parts[0].upper()
        schema = table_parts[1].upper()
        table = table_parts[2].upper()
        
        # First get row count
        row_count_query = f"SELECT COUNT(*) as row_count FROM {fully_qualified_table_name}"
        row_count_df = session.sql(row_count_query)
        row_count_result = row_count_df.collect()
        
        if not row_count_result:
            return {
                "success": False,
                "error": "Could not get row count",
                "table_name": fully_qualified_table_name,
                "row_count": 0,
                "column_profiles": []
            }
        
        total_row_count = row_count_result[0][0]
        
        if total_row_count == 0:
            return {
                "success": True,
                "error": None,
                "table_name": fully_qualified_table_name,
                "row_count": 0,
                "column_profiles": []
            }
        
        # Get column names and types
        column_query = f"""
            SELECT
                column_name,
                data_type,
                ordinal_position
            FROM {database}.information_schema.columns
            WHERE
                table_catalog = '{database}'
                AND table_schema = '{schema}'
                AND table_name = '{table}'
            ORDER BY ordinal_position
        """
        
        column_df = session.sql(column_query)
        column_results = column_df.collect()
        
        if not column_results:
            return {
                "success": False,
                "error": "No columns found",
                "table_name": fully_qualified_table_name,
                "row_count": total_row_count,
                "column_profiles": []
            }
        
        columns = []
        for row in column_results:
            columns.append({
                "column_name": row[0],
                "data_type": row[1],
                "ordinal_position": row[2]
            })
        
        # Build dynamic SQL for profiling
        profile_selects = []
        distinct_selects = []
        
        for col in columns:
            col_name = col["column_name"]
            data_type = col["data_type"].upper()
            # Use IDENTIFIER() function to properly handle column names
            identifier_col = f"IDENTIFIER('{col_name}')"
            
            # Not null count
            profile_selects.append(f'SUM(CASE WHEN {identifier_col} IS NULL THEN 0 ELSE 1 END) as "{col_name}_not_null_count"')
            
            # Distinct count - handle different data types appropriately
            if data_type in ['VARCHAR', 'STRING', 'TEXT', 'CHAR']:
                # For string types, exclude both NULL and empty strings
                distinct_selects.append(f'COUNT(DISTINCT CASE WHEN {identifier_col} IS NULL OR {identifier_col} = \'\' THEN NULL ELSE {identifier_col} END) as "{col_name}_distinct_count"')
            else:
                # For non-string types, only exclude NULL
                distinct_selects.append(f'COUNT(DISTINCT CASE WHEN {identifier_col} IS NULL THEN NULL ELSE {identifier_col} END) as "{col_name}_distinct_count"')
        
        profile_query = f"""
            SELECT
                {','.join(profile_selects)},
                {','.join(distinct_selects)}
            FROM {fully_qualified_table_name}
        """
        
        profile_df = session.sql(profile_query)
        profile_result = profile_df.collect()
        
        if not profile_result:
            return {
                "success": False,
                "error": "Could not get profile data",
                "table_name": fully_qualified_table_name,
                "row_count": total_row_count,
                "column_profiles": []
            }
        
        # Extract profile data for each column
        column_profiles = []
        profile_row = profile_result[0]
        
        for i, col in enumerate(columns):
            col_name = col["column_name"]
            data_type = col["data_type"]
            ordinal_position = col["ordinal_position"]
            
            not_null_count = profile_row[i]
            distinct_count = profile_row[len(columns) + i]
            
            null_count = total_row_count - not_null_count
            null_rate = null_count / total_row_count if total_row_count > 0 else 0
            distinct_rate = distinct_count / not_null_count if not_null_count > 0 else 0
            
            column_profiles.append({
                "column_name": col_name,
                "data_type": data_type,
                "ordinal_position": ordinal_position,
                "not_null_count": not_null_count,
                "null_count": null_count,
                "null_rate": null_rate,
                "distinct_count": distinct_count,
                "distinct_rate": distinct_rate,
                "is_unique": distinct_count == not_null_count and not_null_count > 0,
                "is_not_null": null_count == 0
            })
        
        return {
            "success": True,
            "error": None,
            "table_name": fully_qualified_table_name,
            "row_count": total_row_count,
            "column_profiles": column_profiles
        }
        
    except Exception as e:
        return {
            "success": False,
            "error": str(e),
            "table_name": fully_qualified_table_name,
            "row_count": 0,
            "column_profiles": []
        }
$$;