{{ config(alias='FCT_QSR_TRANSACTION') }}

select * from {{ ref('dm_prep__fct_qsr_transaction') }}
