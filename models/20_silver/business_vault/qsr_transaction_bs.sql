{#-
  Computed satellite on qsr_transaction_nl: business rules for transactions.
  One row per transaction, keyed by hk_qsr_transaction_nl.
-#}
with transactions as (
    select * from {{ ref('qsr_transaction_nl') }} as nl
    where {{ is_not_ghost_record('nl') }}
)

select
    hk_qsr_transaction_nl,
    ldts,

    -- Refunds reduce revenue: merchant credits are booked as negative amounts.
    case
        when transaction_type = 'Merchant Credit' then -gross_transaction_amount
        else gross_transaction_amount
    end as amount_signed,
    transaction_type = 'Spend' as is_spend,

    -- Local time is missing for several providers; fall back to the transaction timestamp.
    coalesce(local_transaction_date, transaction_date) as transaction_ts_local,
    local_transaction_date is not null as is_local_time_known,
    to_date(coalesce(local_transaction_date, transaction_date)) as transaction_local_date,
    hour(coalesce(local_transaction_date, transaction_date)) as transaction_local_hour,
    dayofweekiso(coalesce(local_transaction_date, transaction_date)) as transaction_local_weekday_iso,

    case card_present_indicator
        when 'Card Present' then 'In store'
        when 'Card Not Present' then 'Remote'
        else 'Unknown'
    end as sales_channel,

    -- Most specific category available.
    coalesce(merchant_category_level_3, merchant_category_level_2, merchant_category_level_1, 'Unclassified')
        as merchant_category,
    nullif(currency_code, 'UNKNOWN') as currency_code
from transactions
