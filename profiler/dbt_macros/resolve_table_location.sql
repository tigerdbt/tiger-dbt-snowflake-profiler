{% macro resolve_table_location(table, database=none, schema=none, debug=true) %}
{#
  Helper macro to resolve database and schema for a table.
  If schema/database are not provided, attempts to find them from dbt node information.

  Parameters:
    - table: The name of the table
    - database: The database name (optional)
    - schema: The schema name (optional)
    - debug: Enable debug logging (optional, defaults to false)

  Returns:
    - Dictionary with resolved database, schema, and table names
#}

  {% set resolved = {} %}

  {% if debug %}
    {{ log("DEBUG resolve_table_location: Looking for table '" ~ table ~ "'", info=true) }}
    {{ log("DEBUG resolve_table_location: Provided database='" ~ (database or 'none') ~ "', schema='" ~ (schema or 'none') ~ "'", info=true) }}
    {{ log("DEBUG resolve_table_location: execute=" ~ execute, info=true) }}
  {% endif %}

  {# Try to resolve from dbt graph if schema/database not provided #}
  {% if execute and (not database or not schema) %}
    {% set nodes_list = graph.nodes.values() %}
    {% if debug %}
      {{ log("DEBUG resolve_table_location: Found " ~ (nodes_list | length) ~ " nodes in graph", info=true) }}
    {% endif %}

    {% for node in nodes_list %}

      {% if node.resource_type == 'model' and node.name == table %}
        {% set _ = resolved.update({
          'database': database or node.database or target.database,
          'schema': schema or node.schema or target.schema,
          'table': table,
          'found_in_graph': true
        }) %}
        {% if debug %}
          {{ log("DEBUG resolve_table_location: Found matching node! node.database='" ~ (node.database or 'none') ~ "', node.schema='" ~ (node.schema or 'none') ~ "'", info=true) }}
        {% endif %}
        {% break %}
      {% endif %}
    {% endfor %}
  {% endif %}

  {# Fallback to provided values or target defaults #}
  {% if not resolved %}
    {% set _ = resolved.update({
      'database': database or target.database,
      'schema': schema or target.schema,
      'table': table,
      'found_in_graph': false
    }) %}
    {% if debug %}
      {{ log("DEBUG resolve_table_location: Using fallback - target.database='" ~ (target.database or 'none') ~ "', target.schema='" ~ (target.schema or 'none') ~ "'", info=true) }}
    {% endif %}
  {% endif %}

  {% if debug %}
    {{ log("DEBUG resolve_table_location: Final result - database='" ~ resolved.database ~ "', schema='" ~ resolved.schema ~ "', table='" ~ resolved.table ~ "'", info=true) }}
    {{ log("DEBUG resolve_table_location: Found node in graph: " ~ (resolved.found_in_graph or false), info=true) }}
  {% endif %}

  {{ return(resolved) }}

{% endmacro %}
