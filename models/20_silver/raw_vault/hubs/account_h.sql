{%- set meta -%}
hashkey: hk_account_h
business_keys: ACCOUNT_ID
source_models:
  stg__qsr_transactions:
    rsrc_static: 'SNOWFLAKE_MARKETPLACE/QSR_TRANSACTIONS_SAMPLE'
{%- endset -%}

{{ datavault4dbt.hub(yaml_metadata=meta) }}
