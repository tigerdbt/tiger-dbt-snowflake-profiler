{% macro get_table_metadata(table, database=none, schema=none) %}

{#
  Macro to call the YOUR_DATABASE.YOUR_SCHEMA.get_table_metadata Snowflake UDF
  and print the output to the dbt log.

  Parameters:
    - table: The name of the table to get metadata for
    - database: The database name (optional, defaults to current database or dbt node database)
    - schema: The schema name (optional, defaults to current schema or dbt node schema)
#}

  {% set location = resolve_table_location(table, database, schema) %}
  {% set full_table_name = location.database ~ '.' ~ location.schema ~ '.' ~ location.table %}

  {% set query %}
    call YOUR_DATABASE.YOUR_SCHEMA.get_table_metadata('{{ full_table_name }}')
  {% endset %}

  {% set results = run_query(query) %}

  {% if results %}
    {% set result_value = results.columns[0].values()[0] %}
    {{ log("Table metadata for " ~ full_table_name ~ ": " ~ result_value, info=True) }}
  {% else %}
    {{ log("No results returned from get_table_metadata UDF", info=True) }}
  {% endif %}

{% endmacro %}
