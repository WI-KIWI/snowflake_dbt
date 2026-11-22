{%- set meta -%}
hashkey: hk_payment_processor_h
business_keys: PAYMENT_ID
source_models:
  stg__qsr_transactions:
    rsrc_static: 'SNOWFLAKE_MARKETPLACE/QSR_TRANSACTIONS_SAMPLE'
{%- endset -%}

{{ datavault4dbt.hub(yaml_metadata=meta) }}
