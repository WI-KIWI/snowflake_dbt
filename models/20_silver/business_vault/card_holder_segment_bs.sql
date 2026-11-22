{#-
  Computed satellite on card_h: current card-holder profile with business segments.
  One row per card, keyed by hk_card_h.
-#}
with current_profile as (
    select * from {{ ref('card_holder_qsr_s') }} as s
    where
        is_current
        and {{ is_not_ghost_record('s') }}
)

select
    hk_card_h,
    ldts,

    -- Spend tier from the average last-twelve-months spend.
    -- Thresholds are placeholders: align them with the business before use.
    case
        when card_holder_average_ltm_spend is null then 'Unknown'
        when card_holder_average_ltm_spend < 1000 then 'Low'
        when card_holder_average_ltm_spend < 3000 then 'Medium'
        else 'High'
    end as spend_tier,
    card_holder_total_spend / nullif(card_holder_total_transaction_count, 0) as average_ticket
from current_profile
