{#-
  Use the custom schema name as-is (e.g. EXT_STG) instead of dbt's default
  "<target_schema>_<custom_schema>". Schemas are managed by snowflake_dcm,
  so models must land in exactly those schemas.
-#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim | upper }}
    {%- endif -%}
{%- endmacro %}
