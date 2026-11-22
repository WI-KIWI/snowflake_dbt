{#-
  Filter that removes the datavault4dbt ghost records (unknown / error rows,
  identified by their record source) when reading raw vault objects downstream.
  Usage: where {{ is_not_ghost_record('nl') }}
-#}
{% macro is_not_ghost_record(alias=none) -%}
    {%- set col = (alias ~ '.' if alias else '') ~ var('datavault4dbt.rsrc_alias', 'rsrc') -%}
    {{ col }} not in (
        '{{ var("datavault4dbt.default_unknown_rsrc", "SYSTEM") }}',
        '{{ var("datavault4dbt.default_error_rsrc", "ERROR") }}'
    )
{%- endmacro %}
