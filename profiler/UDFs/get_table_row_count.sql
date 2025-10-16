-- Update this line to use your elevated role that has read access to your data
-- Note: This procedure name differs from the others - update as needed
CREATE OR REPLACE PROCEDURE YOUR_DATABASE.YOUR_SCHEMA.get_table_row_count(table_name STRING)
RETURNS NUMBER
LANGUAGE PYTHON
EXECUTE AS OWNER
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'row_count_handler'
AS
$$
def row_count_handler(session, table_name_str):
    """
    Executes a dynamic SQL query to get the row count of a specified table.
    """
    try:
        query = f"SELECT COUNT(*) FROM IDENTIFIER('{table_name_str}')"
        df = session.sql(query)
        result = df.collect()[0][0]
        return result
    except Exception as e:
        # It's good practice to handle exceptions and return an informative message.
        return f"Error: {e}"
$$;
