{% macro get_table_row_count(table, database=none, schema=none) %}

{#
  Macro to call the YOUR_DATABASE.YOUR_SCHEMA.get_table_row_count Snowflake UDF
  and print the output to the dbt log.

  Parameters:
    - table: The name of the table to get row count for
    - database: The database name (optional, defaults to current database or dbt node database)
    - schema: The schema name (optional, defaults to current schema or dbt node schema)
#}

  {% set location = resolve_table_location(table, database, schema) %}
  {% set full_table_name = location.database ~ '.' ~ location.schema ~ '.' ~ location.table %}

  {% set query %}
    call YOUR_DATABASE.YOUR_SCHEMA.get_table_row_count('{{ full_table_name }}')
  {% endset %}

  {% set results = run_query(query) %}

  {% if results %}
    {% set result_value = results.columns[0].values()[0] %}
    {{ log("Table row count for " ~ full_table_name ~ ": " ~ result_value, info=True) }}
  {% else %}
    {{ log("No results returned from get_table_row_count UDF", info=True) }}
  {% endif %}

{% endmacro %}
