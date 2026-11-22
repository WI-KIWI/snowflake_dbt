{#-
  Data Vault stage for the QSR card transactions (one stage per source table).
  Adds hash keys, hash diffs and load metadata on top of the bronze EXT_STG view.

  ldts: the source has no load timestamp (static marketplace share), so the
        transaction timestamp is used as the "as-of" time. This orders changes of
        the card-holder profile correctly and keeps (hash key, ldts) unique
        within a batch. Swap for a real load timestamp once the source has one.
-#}
{%- set meta -%}
source_model: ext_stg__qsr_transactions_sample
ldts: TRANSACTION_DATE
rsrc: '!SNOWFLAKE_MARKETPLACE/QSR_TRANSACTIONS_SAMPLE'

hashed_columns:
  # --- hubs ---
  hk_card_h:
    - CARD_ID
  hk_account_h:
    - ACCOUNT_ID
  hk_merchant_h:
    - MERCHANT_ID
  hk_payment_processor_h:
    - PAYMENT_ID

  # --- links ---
  hk_card_account_l:
    - CARD_ID
    - ACCOUNT_ID
  hk_qsr_transaction_nl:
    - TRANSACTION_ID
    - CARD_ID
    - MERCHANT_ID
    - PAYMENT_ID

  # --- satellite hash diffs ---
  hd_card_holder_qsr_s:
    is_hashdiff: true
    columns:
      - CARD_TYPE
      - CARD_HOLDER_STATE
      - CARD_HOLDER_CITY
      - CARD_HOLDER_MSA
      - CARD_HOLDER_POSTAL_CODE
      - CARD_HOLDER_POSTAL_CODE_PRESENT
      - CARD_HOLDER_LATITUDE
      - CARD_HOLDER_LONGITUDE
      - CARD_HOLDER_GENERATION
      - CARD_HOLDER_TOTAL_TRANSACTION_COUNT
      - CARD_HOLDER_TOTAL_SPEND
      - CARD_HOLDER_AVERAGE_LTM_SPEND
      - CARD_HOLDER_AVERAGE_LTM_TRANSACTION_COUNT
      - CARD_HOLDER_VINTAGE
      - CARD_HOLDER_PERSONAS
      - CONSISTENT_SHOPPER
  hd_merchant_qsr_s:
    is_hashdiff: true
    columns:
      - MERCHANT_NAME
  hd_payment_processor_qsr_s:
    is_hashdiff: true
    columns:
      - PAYMENT_NAME
{%- endset -%}

{{ datavault4dbt.stage(yaml_metadata=meta) }}
