{{ config(alias='DIM_PAYMENT_PROCESSOR') }}

{#- Payment processor / POS provider dimension. PAYMENT_ID 0 = NO ENTITY. -#}
select
    h.hk_payment_processor_h as payment_processor_key,
    h.payment_id as payment_processor_id,
    s.payment_name as payment_processor_name
from {{ ref('payment_processor_h') }} as h
left join {{ ref('payment_processor_qsr_s') }} as s
    on
        s.hk_payment_processor_h = h.hk_payment_processor_h
        and s.is_current
where {{ is_not_ghost_record('h') }}
