{#- Naming convention for EXT_STG source views: <DATABASE>__<SCHEMA>__<TABLE> of the source -#}
{{
    config(
        alias='CREDITDEBIT_TRANSACTIONS_FAST_FOOD_AND_QUICK_SERVICE_RESTAURANTS__SNOWFLAKE_MARKETPLACE__QSR_TRANSACTIONS_SAMPLE',
        materialized='view'
    )
}}

-- Bronze pass-through view over the Snowflake Marketplace share.
-- Columns are listed explicitly so upstream schema changes surface as errors
-- instead of silently flowing downstream. No transformations in bronze.

select
    account_id,
    card_id,
    transaction_id,
    gross_transaction_amount,
    transaction_date,
    local_transaction_date,
    transaction_type,
    transaction_state,
    transaction_city,
    transaction_msa,
    transaction_postal_code,
    transaction_latitude,
    transaction_longitude,
    merchant_state,
    merchant_city,
    merchant_msa,
    merchant_postal_code,
    merchant_latitude,
    merchant_longitude,
    merchant_store_id,
    merchant_store_location,
    merchant_store_address,
    merchant_category_code,
    top_merchant_category_code,
    merchant_category_level_1,
    merchant_category_level_2,
    merchant_category_level_3,
    currency_code,
    transaction_description,
    card_type,
    card_holder_state,
    card_holder_city,
    card_holder_msa,
    card_holder_postal_code,
    card_holder_postal_code_present,
    card_holder_latitude,
    card_holder_longitude,
    card_holder_generation,
    card_holder_total_transaction_count,
    card_holder_total_spend,
    card_holder_average_ltm_spend,
    card_holder_average_ltm_transaction_count,
    card_holder_vintage,
    card_holder_personas,
    card_present_indicator,
    merchant_id,
    merchant_name,
    payment_id,
    payment_name,
    consistent_shopper
from {{ source('qsr_marketplace', 'QSR_TRANSACTIONS_SAMPLE') }}
