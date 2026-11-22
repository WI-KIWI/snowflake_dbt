{{ config(alias='DIM_CARD') }}

select * from {{ ref('dm_prep__dim_card') }}
