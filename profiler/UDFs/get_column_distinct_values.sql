-- Update this line to use your elevated role that has read access to your data
use role YOUR_ELEVATED_ROLE;

create or replace procedure YOUR_DATABASE.YOUR_SCHEMA.get_column_distinct_values(FULLY_QUALIFIED_TABLE_NAME varchar, COLUMN_NAME varchar)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'get_column_distinct_values_handler'
AS
$$
def get_column_distinct_values_handler(session, fully_qualified_table_name, column_name):
    """
    Gets distinct values for a specific column in a table.
    Only returns actual values if distinct count is 5 or less.
    """
    try:
        # Validate table name format (should be DATABASE.SCHEMA.TABLE)
        table_parts = fully_qualified_table_name.split('.')
        if len(table_parts) != 3:
            return {
                "success": False,
                "error": "Table name must be in format DATABASE.SCHEMA.TABLE",
                "table_name": fully_qualified_table_name,
                "column_name": column_name,
                "distinct_count": 0,
                "distinct_values": [],
                "values_returned": False
            }
        
        database = table_parts[0].upper()
        schema = table_parts[1].upper()
        table = table_parts[2].upper()
        
        # First get the column's data type to handle it appropriately
        column_type_query = f"""
            SELECT column_name, data_type
            FROM {database}.information_schema.columns
            WHERE table_catalog = '{database}'
                AND table_schema = '{schema}'
                AND table_name = '{table}'
                AND UPPER(column_name) = UPPER('{column_name}')
        """
        
        column_type_df = session.sql(column_type_query)
        column_type_result = column_type_df.collect()
        
        if not column_type_result:
            return {
                "success": False,
                "error": f"Column '{column_name}' not found in table",
                "table_name": fully_qualified_table_name,
                "column_name": column_name,
                "distinct_count": 0,
                "distinct_values": [],
                "values_returned": False
            }
        
        # Use the actual column name from the database (preserves original casing)
        actual_column_name = column_type_result[0][0]
        data_type = column_type_result[0][1].upper()
        identifier_col = f"IDENTIFIER('{actual_column_name}')"
        
        # Build distinct count query based on data type
        if data_type in ['VARCHAR', 'STRING', 'TEXT', 'CHAR']:
            # For string types, exclude both NULL and empty strings
            distinct_condition = f"CASE WHEN {identifier_col} IS NULL OR {identifier_col} = '' THEN NULL ELSE {identifier_col} END"
        else:
            # For non-string types, only exclude NULL
            distinct_condition = f"CASE WHEN {identifier_col} IS NULL THEN NULL ELSE {identifier_col} END"
        
        # Get distinct count
        distinct_count_query = f"""
            SELECT COUNT(DISTINCT {distinct_condition}) as distinct_count
            FROM {fully_qualified_table_name}
        """
        
        distinct_count_df = session.sql(distinct_count_query)
        distinct_count_result = distinct_count_df.collect()
        
        if not distinct_count_result:
            return {
                "success": False,
                "error": "Could not get distinct count",
                "table_name": fully_qualified_table_name,
                "column_name": column_name,
                "distinct_count": 0,
                "distinct_values": [],
                "values_returned": False
            }
        
        distinct_count = distinct_count_result[0][0]
        
        # Only return values if distinct count is 5 or less and greater than 0
        should_return_values = distinct_count <= 5 and distinct_count > 0
        distinct_values = []
        
        if should_return_values:
            distinct_values_query = f"""
                SELECT DISTINCT {distinct_condition} as distinct_value
                FROM {fully_qualified_table_name}
                WHERE {distinct_condition} IS NOT NULL
                ORDER BY distinct_value
            """
            
            distinct_values_df = session.sql(distinct_values_query)
            distinct_values_result = distinct_values_df.collect()
            
            for row in distinct_values_result:
                distinct_values.append(row[0])
        
        reason_not_returned = None
        if not should_return_values:
            if distinct_count == 0:
                reason_not_returned = "No distinct values found"
            elif distinct_count > 5:
                reason_not_returned = "Too many distinct values (>5)"
            else:
                reason_not_returned = "Unknown reason"
        
        return {
            "success": True,
            "error": None,
            "table_name": fully_qualified_table_name,
            "column_name": actual_column_name,
            "distinct_count": distinct_count,
            "distinct_values": distinct_values,
            "values_returned": should_return_values,
            "reason_not_returned": reason_not_returned
        }
        
    except Exception as e:
        return {
            "success": False,
            "error": str(e),
            "table_name": fully_qualified_table_name,
            "column_name": column_name,
            "distinct_count": 0,
            "distinct_values": [],
            "values_returned": False
        }
$$;