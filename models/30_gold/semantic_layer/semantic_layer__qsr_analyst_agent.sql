{{ config(
    materialized='cortex_agent',
    alias='QSR_ANALYST_AGENT',
    meta={
        'agent_comment': 'Answers questions about QSR card transactions using SV_QSR_TRANSACTIONS.',
        'agent_profile': {'display_name': 'QSR Analyst'}
    }
) }}
models:
  orchestration: auto

instructions:
  response: >
    You are an analyst for fast-food and quick-service restaurant (QSR) card transactions.
    Answer concisely, state the time period and filters you used, and format money in USD
    with two decimals. Mention that the data is a sample of card transactions, not total
    market sales, when you report totals.
  orchestration: >
    Use the QSR_Transactions tool for any question about sales, transactions, ticket size,
    customers, restaurant brands, categories, channels, locations or time trends.
  sample_questions:
    - question: "Which 10 restaurant brands had the highest gross sales?"
    - question: "How does the average ticket differ between in-store and remote orders?"
    - question: "Show monthly net sales for Starbucks."
    - question: "Which generation spends the most on QSR?"

tools:
  - tool_spec:
      type: cortex_analyst_text_to_sql
      name: QSR_Transactions
      description: >
        QSR card transactions (Jan-Jun 2024 sample) with gross and net sales, transaction
        count, average ticket and unique cards, by brand, category, sales channel, store
        location, card-holder profile and date.

tool_resources:
  QSR_Transactions:
    semantic_view: '{{ ref("semantic_layer__qsr_transactions") }}'
    execution_environment:
      type: warehouse
      warehouse: {{ target.warehouse }}
