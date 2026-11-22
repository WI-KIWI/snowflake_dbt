{#-
  Materialization: cortex_agent
  Creates a Snowflake Cortex Agent from the model body, which is the agent
  specification (YAML). Use ref() in the body to point tools at semantic views,
  so dbt builds those first.

  Config (under meta, as dbt requires for custom keys):
    meta.agent_comment  (str)   agent comment
    meta.agent_profile  (dict)  e.g. {"display_name": "QSR Analyst"}

  Docs: https://docs.snowflake.com/en/sql-reference/sql/create-agent
-#}
{% materialization cortex_agent, adapter='snowflake' -%}

  {%- set target_relation = api.Relation.create(
        database=database, schema=schema, identifier=model['alias'], type='view') -%}
  {%- set meta = config.get('meta', {}) or {} -%}
  {%- set agent_comment = meta.get('agent_comment') -%}
  {%- set agent_profile = meta.get('agent_profile') -%}

  {% set original_query_tag = set_query_tag() %}
  {{ run_hooks(pre_hooks) }}

  {% call statement('main') -%}
    create or replace agent {{ target_relation }}
      {%- if agent_comment %}
      comment = '{{ agent_comment | replace("'", "''") }}'
      {%- endif %}
      {%- if agent_profile %}
      profile = '{{ tojson(agent_profile) | replace("'", "''") }}'
      {%- endif %}
      copy grants
    from specification
    $$
{{ sql }}
    $$
  {%- endcall %}

  {{ run_hooks(post_hooks) }}
  {% do unset_query_tag(original_query_tag) %}

  {{ return({'relations': [target_relation]}) }}

{%- endmaterialization %}
