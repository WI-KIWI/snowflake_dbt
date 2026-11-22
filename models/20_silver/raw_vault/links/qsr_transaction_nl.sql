{#-
  Non-historized link: one row per card transaction (immutable event).
  TRANSACTION_ID is the dependent child key; transaction-level attributes
  (amount, location, store, merchant category) are the payload.
-#}
{%- set meta -%}
link_hashkey: hk_qsr_transaction_nl
foreign_hashkeys:
  - hk_card_h
  - hk_merchant_h
  - hk_payment_processor_h
payload:
  - TRANSACTION_ID
  - GROSS_TRANSACTION_AMOUNT
  - CURRENCY_CODE
  - TRANSACTION_DATE
  - LOCAL_TRANSACTION_DATE
  - TRANSACTION_TYPE
  - TRANSACTION_DESCRIPTION
  - CARD_PRESENT_INDICATOR
  - TRANSACTION_STATE
  - TRANSACTION_CITY
  - TRANSACTION_MSA
  - TRANSACTION_POSTAL_CODE
  - TRANSACTION_LATITUDE
  - TRANSACTION_LONGITUDE
  - MERCHANT_STATE
  - MERCHANT_CITY
  - MERCHANT_MSA
  - MERCHANT_POSTAL_CODE
  - MERCHANT_LATITUDE
  - MERCHANT_LONGITUDE
  - MERCHANT_STORE_ID
  - MERCHANT_STORE_LOCATION
  - MERCHANT_STORE_ADDRESS
  - MERCHANT_CATEGORY_CODE
  - TOP_MERCHANT_CATEGORY_CODE
  - MERCHANT_CATEGORY_LEVEL_1
  - MERCHANT_CATEGORY_LEVEL_2
  - MERCHANT_CATEGORY_LEVEL_3
source_models:
  stg__qsr_transactions:
    rsrc_static: 'SNOWFLAKE_MARKETPLACE/QSR_TRANSACTIONS_SAMPLE'
{%- endset -%}

{{ datavault4dbt.nh_link(yaml_metadata=meta) }}
