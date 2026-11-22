{{ config(alias='FCT_QSR_TRANSACTION') }}

{#- Transaction fact: one row per QSR card transaction. -#}
select
    -- keys
    nl.hk_qsr_transaction_nl as transaction_key,
    nl.transaction_id as transaction_id,
    nl.hk_card_h as card_key,
    nl.hk_merchant_h as merchant_key,
    nl.hk_payment_processor_h as payment_processor_key,

    -- time
    nl.transaction_date as transaction_ts,
    bs.transaction_ts_local as transaction_ts_local,
    bs.is_local_time_known as is_local_time_known,
    bs.transaction_local_date as transaction_date,
    bs.transaction_local_hour as transaction_hour,
    bs.transaction_local_weekday_iso as transaction_weekday_iso,

    -- measures
    nl.gross_transaction_amount as amount_gross,
    bs.amount_signed as amount_signed,
    bs.currency_code as currency_code,

    -- transaction attributes
    nl.transaction_type as transaction_type,
    bs.is_spend as is_spend,
    bs.sales_channel as sales_channel,
    nl.transaction_description as statement_descriptor,

    -- merchant category
    nl.merchant_category_code as mcc,
    nl.merchant_category_level_1 as category_level_1,
    nl.merchant_category_level_2 as category_level_2,
    nl.merchant_category_level_3 as category_level_3,
    bs.merchant_category as merchant_category,

    -- store / merchant location
    nl.merchant_store_id as store_id,
    nl.merchant_store_location as store_name,
    nl.merchant_store_address as store_address,
    nl.merchant_city as store_city,
    nl.merchant_state as store_state,
    nl.merchant_postal_code as store_postal_code,
    nl.merchant_msa as store_msa,
    nl.merchant_latitude as store_latitude,
    nl.merchant_longitude as store_longitude,

    -- where the transaction was made
    nl.transaction_city as transaction_city,
    nl.transaction_state as transaction_state,
    nl.transaction_postal_code as transaction_postal_code,
    nl.transaction_msa as transaction_msa,
    nl.transaction_latitude as transaction_latitude,
    nl.transaction_longitude as transaction_longitude
from {{ ref('qsr_transaction_nl') }} as nl
join {{ ref('qsr_transaction_bs') }} as bs
    on bs.hk_qsr_transaction_nl = nl.hk_qsr_transaction_nl
