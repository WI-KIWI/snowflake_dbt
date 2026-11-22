{{ config(alias='DIM_CARD') }}

{#- Card dimension: one row per card with its current card-holder profile. -#}
with cards as (
    select * from {{ ref('card_h') }} as h
    where {{ is_not_ghost_record('h') }}
),

profile as (
    select * from {{ ref('card_holder_qsr_s') }}
    where is_current
),

segment as (
    select * from {{ ref('card_holder_segment_bs') }}
),

card_account as (
    select
        l.hk_card_h,
        a.account_id
    from {{ ref('card_account_l') }} as l
    join {{ ref('account_h') }} as a
        on
            a.hk_account_h = l.hk_account_h
            and {{ is_not_ghost_record('a') }}
)

select
    cards.hk_card_h as card_key,
    cards.card_id as card_id,
    card_account.account_id as account_id,
    profile.card_type as card_type,
    profile.card_holder_generation as holder_generation,
    profile.card_holder_personas as holder_personas,
    profile.card_holder_vintage as holder_vintage_months,
    profile.card_holder_state as home_state,
    profile.card_holder_city as home_city,
    profile.card_holder_msa as home_msa,
    profile.card_holder_postal_code as home_postal_code,
    profile.card_holder_latitude as home_latitude,
    profile.card_holder_longitude as home_longitude,
    profile.card_holder_total_transaction_count as lifetime_transaction_count,
    profile.card_holder_total_spend as lifetime_spend,
    profile.card_holder_average_ltm_spend as avg_ltm_spend,
    profile.card_holder_average_ltm_transaction_count as avg_ltm_transaction_count,
    profile.consistent_shopper as consistent_shopper_flag,
    segment.spend_tier as spend_tier,
    segment.average_ticket as average_ticket,
    profile.ldts as profile_valid_from
from cards
left join profile on profile.hk_card_h = cards.hk_card_h
left join segment on segment.hk_card_h = cards.hk_card_h
left join card_account on card_account.hk_card_h = cards.hk_card_h
