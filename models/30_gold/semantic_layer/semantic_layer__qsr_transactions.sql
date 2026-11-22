{{ config(materialized='semantic_view', alias='SV_QSR_TRANSACTIONS', copy_grants=true) }}

{#-
  Semantic view over the DATA_MARTS star schema (built with dbt_semantic_view).
  Comments and synonyms are read by Cortex Analyst: keep them business-friendly.
-#}

TABLES (
    transactions AS {{ ref('data_marts__fct_qsr_transaction') }}
        PRIMARY KEY (transaction_key)
        WITH SYNONYMS ('purchases', 'sales', 'orders')
        COMMENT = 'One row per card transaction at a fast-food / quick-service restaurant (QSR).',
    cards AS {{ ref('data_marts__dim_card') }}
        PRIMARY KEY (card_key)
        WITH SYNONYMS ('customers', 'card holders', 'consumers')
        COMMENT = 'Payment cards with the current card-holder profile.',
    merchants AS {{ ref('data_marts__dim_merchant') }}
        PRIMARY KEY (merchant_key)
        WITH SYNONYMS ('restaurants', 'brands', 'chains')
        COMMENT = 'Normalized merchant brands. merchant_id 0 means the merchant could not be identified.',
    payment_processors AS {{ ref('data_marts__dim_payment_processor') }}
        PRIMARY KEY (payment_processor_key)
        WITH SYNONYMS ('POS providers', 'payment providers')
        COMMENT = 'Point-of-sale / payment processor used for the transaction.'
)

RELATIONSHIPS (
    transactions_to_cards      AS transactions (card_key)              REFERENCES cards,
    transactions_to_merchants  AS transactions (merchant_key)          REFERENCES merchants,
    transactions_to_processors AS transactions (payment_processor_key) REFERENCES payment_processors
)

FACTS (
    transactions.amount_gross  AS amount_gross
        COMMENT = 'Transaction amount as charged.',
    transactions.amount_signed AS amount_signed
        COMMENT = 'Transaction amount with merchant credits (refunds) as negative values.'
)

DIMENSIONS (
    -- join keys (exposed so verified queries can join the logical tables)
    transactions.card_key AS card_key
        COMMENT = 'Join key to cards. Technical hash key, do not display.',
    transactions.merchant_key AS merchant_key
        COMMENT = 'Join key to merchants. Technical hash key, do not display.',
    transactions.payment_processor_key AS payment_processor_key
        COMMENT = 'Join key to payment processors. Technical hash key, do not display.',
    cards.card_key AS card_key
        COMMENT = 'Card key. Technical hash key, do not display.',
    merchants.merchant_key AS merchant_key
        COMMENT = 'Merchant key. Technical hash key, do not display.',
    payment_processors.payment_processor_key AS payment_processor_key
        COMMENT = 'Payment processor key. Technical hash key, do not display.',

    -- time
    transactions.transaction_date AS transaction_date
        WITH SYNONYMS ('date', 'day')
        COMMENT = 'Local date of the transaction.',
    transactions.transaction_month AS DATE_TRUNC('MONTH', transaction_date)
        WITH SYNONYMS ('month')
        COMMENT = 'First day of the month of the transaction.',
    transactions.transaction_hour AS transaction_hour
        COMMENT = 'Local hour of day of the transaction (0-23).',
    transactions.transaction_weekday_iso AS transaction_weekday_iso
        COMMENT = 'ISO day of week: 1 = Monday ... 7 = Sunday.',

    -- transaction attributes
    transactions.transaction_type AS transaction_type
        COMMENT = 'Spend, Other, Fee, Merchant Credit, Adjustment, Funds Transfer or ATM Withdrawal.',
    transactions.is_spend AS is_spend
        COMMENT = 'True for purchases (transaction_type = Spend).',
    transactions.sales_channel AS sales_channel
        WITH SYNONYMS ('channel')
        COMMENT = 'In store (card present), Remote (card not present) or Unknown.',
    transactions.merchant_category AS merchant_category
        WITH SYNONYMS ('cuisine', 'category')
        COMMENT = 'Most specific merchant category, e.g. QSR Burgers, Coffee / Tea, Pizza Restaurants.',
    transactions.currency_code AS currency_code
        COMMENT = 'Transaction currency (null when unknown).',
    transactions.store_state AS store_state
        COMMENT = 'US state of the store (two-letter code).',
    transactions.store_city AS store_city
        COMMENT = 'City of the store.',
    transactions.transaction_state AS transaction_state
        COMMENT = 'US state where the transaction was made (two-letter code).',

    -- card holder
    cards.card_type AS card_type
        COMMENT = 'Debit, Credit, Payroll, General Purpose, ...',
    cards.holder_generation AS holder_generation
        WITH SYNONYMS ('generation', 'age group')
        COMMENT = 'Card-holder generation: Gen Z, Millennial, Gen X, Baby Boomer.',
    cards.spend_tier AS spend_tier
        COMMENT = 'Card-holder spend tier from average last-twelve-months spend: Low, Medium, High, Unknown.',
    cards.home_state AS home_state
        COMMENT = 'US state where the card holder lives.',

    -- merchant / processor
    merchants.merchant_name AS merchant_name
        WITH SYNONYMS ('restaurant', 'brand', 'chain')
        COMMENT = 'Merchant brand name, e.g. MCDONALDS, STARBUCKS. NO ENTITY = unidentified.',
    payment_processors.payment_processor_name AS payment_processor_name
        WITH SYNONYMS ('POS provider')
        COMMENT = 'Payment processor, e.g. SQUARE POS, TOAST. NO ENTITY = none.'
)

METRICS (
    transactions.transaction_count AS COUNT(transactions.transaction_key)
        WITH SYNONYMS ('number of transactions', 'visits')
        COMMENT = 'Number of transactions.',
    transactions.gross_sales AS SUM(transactions.amount_gross)
        WITH SYNONYMS ('revenue', 'sales', 'spend')
        COMMENT = 'Sum of transaction amounts as charged.',
    transactions.net_sales AS SUM(transactions.amount_signed)
        COMMENT = 'Sum of transaction amounts with refunds (merchant credits) subtracted.',
    transactions.average_ticket AS AVG(transactions.amount_gross)
        WITH SYNONYMS ('average order value', 'AOV', 'average transaction amount')
        COMMENT = 'Average transaction amount.',
    transactions.unique_cards AS COUNT(DISTINCT transactions.card_key)
        WITH SYNONYMS ('unique customers', 'distinct card holders')
        COMMENT = 'Number of distinct cards that transacted.'
)

COMMENT = 'QSR card transactions: sales, ticket size and customers by restaurant brand, category, channel, location and time.'

AI_SQL_GENERATION 'The data is a sample of US card transactions from 2024-01-01 to 2024-06-30 (UTC); because transaction_date is the local date, a few transactions fall on 2023-12-31. Amounts are in USD. When ranking or listing restaurant brands, exclude merchant_name = ''NO ENTITY'' (unidentified merchants) unless the user asks for it. When ranking payment processors, exclude payment_processor_name = ''NO ENTITY''. Never display card_key, merchant_key or payment_processor_key; use them only for joins. "Sales" means gross_sales unless the user mentions refunds or net sales.'

{#-
  Verified queries: questions with SQL checked against the data. Cortex Analyst reuses
  them for similar questions; ONBOARDING_QUESTION = TRUE shows them as starter questions.
  SQL uses the logical table names with a "__" prefix and the semantic view's dimension
  and fact names. VERIFIED_AT is seconds since the Unix epoch.
-#}
AI_VERIFIED_QUERIES (
    top_brands_by_gross_sales AS (
        QUESTION 'Which 10 restaurant brands had the highest gross sales?'
        ONBOARDING_QUESTION TRUE
        VERIFIED_AT 1795042800
        SQL $$
            SELECT m.merchant_name,
                   SUM(t.amount_gross) AS gross_sales,
                   COUNT(*)            AS transaction_count
            FROM __transactions AS t
            JOIN __merchants    AS m ON t.merchant_key = m.merchant_key
            WHERE m.merchant_name <> 'NO ENTITY'
            GROUP BY m.merchant_name
            ORDER BY gross_sales DESC
            LIMIT 10
        $$
    ),
    monthly_sales AS (
        QUESTION 'What were the gross sales and number of transactions per month?'
        ONBOARDING_QUESTION TRUE
        VERIFIED_AT 1795042800
        SQL $$
            SELECT t.transaction_month,
                   SUM(t.amount_gross) AS gross_sales,
                   COUNT(*)            AS transaction_count
            FROM __transactions AS t
            GROUP BY t.transaction_month
            ORDER BY t.transaction_month
        $$
    ),
    average_ticket_by_channel AS (
        QUESTION 'How does the average ticket differ between in-store and remote orders?'
        ONBOARDING_QUESTION TRUE
        VERIFIED_AT 1795042800
        SQL $$
            SELECT t.sales_channel,
                   AVG(t.amount_gross) AS average_ticket,
                   COUNT(*)            AS transaction_count
            FROM __transactions AS t
            GROUP BY t.sales_channel
            ORDER BY average_ticket DESC
        $$
    ),
    gross_sales_by_generation AS (
        QUESTION 'Which card-holder generation spends the most on QSR?'
        ONBOARDING_QUESTION TRUE
        VERIFIED_AT 1795042800
        SQL $$
            SELECT c.holder_generation,
                   SUM(t.amount_gross)        AS gross_sales,
                   COUNT(DISTINCT t.card_key) AS unique_cards,
                   AVG(t.amount_gross)        AS average_ticket
            FROM __transactions AS t
            JOIN __cards        AS c ON t.card_key = c.card_key
            GROUP BY c.holder_generation
            ORDER BY gross_sales DESC
        $$
    ),
    net_sales_by_category AS (
        QUESTION 'What are the net sales by merchant category?'
        VERIFIED_AT 1795042800
        SQL $$
            SELECT t.merchant_category,
                   SUM(t.amount_signed) AS net_sales,
                   COUNT(*)             AS transaction_count
            FROM __transactions AS t
            GROUP BY t.merchant_category
            ORDER BY net_sales DESC
        $$
    ),
    busiest_hours AS (
        QUESTION 'What are the busiest hours of the day by number of transactions?'
        VERIFIED_AT 1795042800
        SQL $$
            SELECT t.transaction_hour,
                   COUNT(*)            AS transaction_count,
                   SUM(t.amount_gross) AS gross_sales
            FROM __transactions AS t
            GROUP BY t.transaction_hour
            ORDER BY transaction_count DESC
        $$
    ),
    refund_share AS (
        QUESTION 'What share of transactions and sales are refunds?'
        VERIFIED_AT 1795042800
        SQL $$
            SELECT COUNT_IF(t.transaction_type = 'Merchant Credit') / COUNT(*)            AS refund_transaction_share,
                   SUM(IFF(t.transaction_type = 'Merchant Credit', t.amount_gross, 0))
                     / NULLIF(SUM(t.amount_gross), 0)                                   AS refund_amount_share
            FROM __transactions AS t
        $$
    ),
    top_payment_processors AS (
        QUESTION 'Which payment processors handle the most transactions?'
        VERIFIED_AT 1795042800
        SQL $$
            SELECT p.payment_processor_name,
                   COUNT(*)            AS transaction_count,
                   SUM(t.amount_gross) AS gross_sales
            FROM __transactions       AS t
            JOIN __payment_processors AS p ON t.payment_processor_key = p.payment_processor_key
            WHERE p.payment_processor_name <> 'NO ENTITY'
            GROUP BY p.payment_processor_name
            ORDER BY transaction_count DESC
        $$
    )
)
