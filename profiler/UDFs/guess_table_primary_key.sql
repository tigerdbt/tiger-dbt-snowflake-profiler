-- create using sysadmin with elevated privileges to read from all databases
use role sysadmin;
-- Update this line to use your elevated role that has read access to your data

create or replace procedure YOUR_DATABASE.YOUR_SCHEMA.guess_table_primary_key(FULLY_QUALIFIED_TABLE_NAME varchar)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'guess_table_primary_key_handler'
AS
$$
def guess_table_primary_key_handler(session, fully_qualified_table_name):
    """
    Attempts to guess the primary key of a table by analyzing column uniqueness and nullability.
    Returns both single-column and multi-column primary key candidates.
    """
    try:
        # Validate table name format (should be DATABASE.SCHEMA.TABLE)
        table_parts = fully_qualified_table_name.split('.')
        if len(table_parts) != 3:
            return {
                "success": False,
                "error": "Table name must be in format DATABASE.SCHEMA.TABLE",
                "table_name": fully_qualified_table_name,
                "single_column_primary_key": None,
                "multi_column_primary_key": [],
                "primary_key_confidence": "none"
            }
        
        database = table_parts[0].upper()
        schema = table_parts[1].upper()
        table = table_parts[2].upper()
        
        # Get row count first
        row_count_query = f"SELECT COUNT(*) as row_count FROM {fully_qualified_table_name}"
        row_count_df = session.sql(row_count_query)
        row_count_result = row_count_df.collect()
        
        if not row_count_result:
            return {
                "success": False,
                "error": "Could not get row count",
                "table_name": fully_qualified_table_name,
                "single_column_primary_key": None,
                "multi_column_primary_key": [],
                "primary_key_confidence": "none"
            }
        
        total_row_count = row_count_result[0][0]
        
        if total_row_count == 0:
            return {
                "success": True,
                "error": None,
                "table_name": fully_qualified_table_name,
                "single_column_primary_key": None,
                "multi_column_primary_key": [],
                "primary_key_confidence": "none",
                "reason": "Table is empty"
            }
        
        # Get column metadata and calculate profiles
        column_query = f"""
            SELECT
                column_name,
                ordinal_position,
                data_type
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
                "single_column_primary_key": None,
                "multi_column_primary_key": [],
                "primary_key_confidence": "none"
            }
        
        columns = []
        for row in column_results:
            columns.append({
                "column_name": row[0],
                "ordinal_position": row[1],
                "data_type": row[2]
            })
        
        # Build profile query to get not null and distinct counts
        profile_selects = []
        distinct_selects = []
        
        for col in columns:
            col_name = col["column_name"]
            data_type = col["data_type"].upper()
            identifier_col = f"IDENTIFIER('{col_name}')"
            
            profile_selects.append(f'SUM(CASE WHEN {identifier_col} IS NULL THEN 0 ELSE 1 END) as "{col_name}_not_null_count"')
            
            # Handle different data types appropriately for distinct count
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
                "single_column_primary_key": None,
                "multi_column_primary_key": [],
                "primary_key_confidence": "none"
            }
        
        # Analyze columns for primary key candidates
        candidate_columns = []
        profile_row = profile_result[0]
        
        for i, col in enumerate(columns):
            col_name = col["column_name"]
            data_type = col["data_type"]
            ordinal_position = col["ordinal_position"]
            
            not_null_count = profile_row[i]
            distinct_count = profile_row[len(columns) + i]
            
            is_not_null = not_null_count == total_row_count
            is_unique = distinct_count == not_null_count and not_null_count > 0
            
            # Column is a candidate if it's not null and unique
            if is_not_null and is_unique:
                candidate_columns.append({
                    "column_name": col_name,
                    "ordinal_position": ordinal_position,
                    "data_type": data_type,
                    "not_null_count": not_null_count,
                    "distinct_count": distinct_count
                })
        
        # Sort candidates by ordinal position (prefer earlier columns)
        candidate_columns.sort(key=lambda x: x["ordinal_position"])
        
        single_column_pk = None
        multi_column_pk = []
        confidence = "none"
        
        if len(candidate_columns) > 0:
            # Take first candidate as single column primary key
            single_column_pk = candidate_columns[0]["column_name"]
            confidence = "high"
        else:
            # Try to find multi-column primary key
            # Check combinations of first few columns (up to 5)
            max_columns_to_check = min(5, len(columns))
            combination_found = False
            
            for num_cols in range(2, max_columns_to_check + 1):
                if combination_found:
                    break
                    
                test_columns = []
                for i in range(num_cols):
                    col_name = columns[i]["column_name"]
                    not_null_count = profile_row[i]
                    
                    # Only include columns that are not null
                    if not_null_count == total_row_count:
                        test_columns.append(col_name)
                
                if len(test_columns) == num_cols:
                    # Test if this combination is unique
                    # Build the IDENTIFIER expressions separately to avoid f-string backslash issues
                    identifier_exprs = [f"IDENTIFIER('{col}')" for col in test_columns]
                    combination_query = f"""
                        SELECT COUNT(DISTINCT {', '.join(identifier_exprs)}) as combination_distinct_count
                        FROM {fully_qualified_table_name}
                    """
                    
                    combination_df = session.sql(combination_query)
                    combination_result = combination_df.collect()
                    
                    if combination_result:
                        combination_distinct_count = combination_result[0][0]
                        
                        if combination_distinct_count == total_row_count:
                            multi_column_pk = test_columns
                            confidence = "medium"
                            combination_found = True
        
        return {
            "success": True,
            "error": None,
            "table_name": fully_qualified_table_name,
            "row_count": total_row_count,
            "single_column_primary_key": single_column_pk,
            "multi_column_primary_key": multi_column_pk,
            "primary_key_confidence": confidence,
            "candidate_columns": [col["column_name"] for col in candidate_columns],
            "analysis_notes": {
                "total_columns": len(columns),
                "single_column_candidates": len(candidate_columns),
                "has_multi_column_option": len(multi_column_pk) > 0
            }
        }
        
    except Exception as e:
        return {
            "success": False,
            "error": str(e),
            "table_name": fully_qualified_table_name,
            "single_column_primary_key": None,
            "multi_column_primary_key": [],
            "primary_key_confidence": "none"
        }
$$;