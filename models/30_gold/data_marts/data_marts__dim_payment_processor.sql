{{ config(alias='DIM_PAYMENT_PROCESSOR') }}

select * from {{ ref('dm_prep__dim_payment_processor') }}
