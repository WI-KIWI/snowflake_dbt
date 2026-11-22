{{ config(alias='DIM_MERCHANT') }}

select * from {{ ref('dm_prep__dim_merchant') }}
