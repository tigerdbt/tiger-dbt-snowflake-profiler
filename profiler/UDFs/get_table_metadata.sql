-- Update this line to use your elevated role that has read access to your data
use role YOUR_ELEVATED_ROLE;
create or replace procedure YOUR_DATABASE.YOUR_SCHEMA.get_table_metadata(FULLY_QUALIFIED_TABLE_NAME varchar)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'get_table_metadata_handler'
AS
$$
import json
import re

def get_table_metadata_handler(session, fully_qualified_table_name):
    """
    Gets table metadata including column information and table properties.
    """
    try:
        # Validate table name format (should be DATABASE.SCHEMA.TABLE)
        table_parts = fully_qualified_table_name.split('.')
        if len(table_parts) != 3:
            return {
                "success": False,
                "error": "Table name must be in format DATABASE.SCHEMA.TABLE",
                "table_name": fully_qualified_table_name,
                "columns": [],
                "table_info": {}
            }
        
        database = table_parts[0].upper()
        schema = table_parts[1].upper()
        table = table_parts[2].upper()
        
        # Get table information (last altered, table type, etc.)
        table_info_query = f"""
            SELECT 
                table_type,
                last_altered,
                DATEDIFF('day', last_altered, CURRENT_TIMESTAMP()) as days_since_last_altered,
                created,
                comment as table_comment
            FROM {database}.information_schema.tables
            WHERE table_catalog = '{database}'
                AND table_schema = '{schema}'
                AND table_name = '{table}'
        """
        
        table_info_df = session.sql(table_info_query)
        table_info_result = table_info_df.collect()
        
        if not table_info_result:
            return {
                "success": False,
                "error": "Table not found",
                "table_name": fully_qualified_table_name,
                "columns": [],
                "table_info": {}
            }
        
        table_info_row = table_info_result[0]
        table_info = {
            "table_type": table_info_row[0],
            "last_altered": str(table_info_row[1]) if table_info_row[1] else None,
            "days_since_last_altered": table_info_row[2],
            "created": str(table_info_row[3]) if table_info_row[3] else None,
            "table_comment": table_info_row[4]
        }
        
        # Get column metadata
        column_query = f"""
            SELECT
                CASE
                    WHEN
                        LENGTH(REGEXP_REPLACE(column_name, '[^a-z]', '')) > 0 OR
                        IS_INTEGER(TRY_TO_NUMBER(SUBSTR(column_name, 0, 1), 'TM9'))
                    THEN column_name
                    ELSE LOWER(column_name)
                END as column_name,
                ordinal_position,
                data_type,
                character_maximum_length,
                numeric_scale,
                numeric_precision,
                is_nullable,
                column_default,
                comment as column_comment,
                CASE
                    WHEN
                        LENGTH(REGEXP_REPLACE(column_name, '[^a-z]', '')) > 0 OR
                        IS_INTEGER(TRY_TO_NUMBER(SUBSTR(column_name, 0, 1), 'TM9'))
                    THEN TRUE
                    ELSE FALSE
                END as quote_identified
            FROM {database}.information_schema.columns
            WHERE
                table_catalog = '{database}'
                AND table_schema = '{schema}'
                AND table_name = '{table}'
            ORDER BY ordinal_position
        """
        
        column_df = session.sql(column_query)
        column_results = column_df.collect()
        
        columns = []
        for row in column_results:
            columns.append({
                "column_name": row[0],
                "ordinal_position": row[1],
                "data_type": row[2],
                "character_maximum_length": row[3],
                "numeric_scale": row[4],
                "numeric_precision": row[5],
                "is_nullable": row[6],
                "column_default": row[7],
                "column_comment": row[8],
                "quote_identified": row[9]
            })
        
        return {
            "success": True,
            "error": None,
            "table_name": fully_qualified_table_name,
            "columns": columns,
            "table_info": table_info
        }
        
    except Exception as e:
        return {
            "success": False,
            "error": str(e),
            "table_name": fully_qualified_table_name,
            "columns": [],
            "table_info": {}
        }
$$;