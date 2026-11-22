{{ config(alias='DIM_MERCHANT') }}

{#- Merchant dimension: normalized merchant brand. MERCHANT_ID 0 = NO ENTITY. -#}
select
    h.hk_merchant_h as merchant_key,
    h.merchant_id as merchant_id,
    s.merchant_name as merchant_name,
    h.merchant_id = 0 as is_unidentified_merchant
from {{ ref('merchant_h') }} as h
left join {{ ref('merchant_qsr_s') }} as s
    on
        s.hk_merchant_h = h.hk_merchant_h
        and s.is_current
where {{ is_not_ghost_record('h') }}
