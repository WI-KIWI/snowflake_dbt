{#- Card belongs to account (1 account per card in the source data). -#}
{%- set meta -%}
link_hashkey: hk_card_account_l
foreign_hashkeys:
  - hk_card_h
  - hk_account_h
source_models:
  stg__qsr_transactions:
    rsrc_static: 'SNOWFLAKE_MARKETPLACE/QSR_TRANSACTIONS_SAMPLE'
{%- endset -%}

{{ datavault4dbt.link(yaml_metadata=meta) }}
