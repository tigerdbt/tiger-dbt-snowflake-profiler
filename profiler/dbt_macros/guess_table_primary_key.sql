{% macro guess_table_primary_key(table, database=none, schema=none) %}

{#
  Macro to call the YOUR_DATABASE.YOUR_SCHEMA.guess_table_primary_key Snowflake UDF
  and print the output to the dbt log.

  Parameters:
    - table: The name of the table to guess primary key for
    - database: The database name (optional, defaults to current database or dbt node database)
    - schema: The schema name (optional, defaults to current schema or dbt node schema)
#}

  {% set location = resolve_table_location(table, database, schema) %}
  {% set full_table_name = location.database ~ '.' ~ location.schema ~ '.' ~ location.table %}

  {% set query %}
    call YOUR_DATABASE.YOUR_SCHEMA.guess_table_primary_key('{{ full_table_name }}')
  {% endset %}

  {% set results = run_query(query) %}

  {% if results %}
    {% set result_value = results.columns[0].values()[0] %}
    {{ log("Guessed primary key for " ~ full_table_name ~ ": " ~ result_value, info=True) }}
  {% else %}
    {{ log("No results returned from guess_table_primary_key UDF", info=True) }}
  {% endif %}

{% endmacro %}
