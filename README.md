# snowflake_dbt

[![dbt pipeline](https://github.com/WI-KIWI/snowflake_dbt/actions/workflows/dbt.yml/badge.svg?branch=main)](https://github.com/WI-KIWI/snowflake_dbt/actions/workflows/dbt.yml)
[![dbt-core](https://img.shields.io/badge/dbt--core-1.12-FF694B?logo=dbt&logoColor=white)](https://github.com/dbt-labs/dbt-core)
[![datavault4dbt](https://img.shields.io/badge/Data%20Vault-datavault4dbt-0A6EBD)](https://github.com/ScalefreeCOM/datavault4dbt)
[![uv](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/astral-sh/uv/main/assets/badge/v0.json)](https://github.com/astral-sh/uv)
[![prek](https://img.shields.io/badge/prek-enabled-brightgreen)](https://github.com/j178/prek)
[![sqlfluff](https://img.shields.io/badge/SQL%20style-sqlfluff-2F8BD8)](https://github.com/sqlfluff/sqlfluff)
[![yamlfmt](https://img.shields.io/badge/code%20style-yamlfmt-blue)](https://github.com/google/yamlfmt)
[![yamllint](https://img.shields.io/badge/lint-yamllint-blue)](https://github.com/adrienverge/yamllint)
[![Dependabot](https://img.shields.io/badge/dependabot-enabled-025E8C?logo=dependabot)](.github/dependabot.yml)

dbt-core project that transforms data through the medallion layers
(`"10_BRONZE"` → `"20_SILVER"` → `"30_GOLD"`). The databases, schemas, the dbt role
`TECH_ROLE__DBT` and the warehouse `DBT_WH` are created by the companion
[snowflake_dcm](https://github.com/WI-KIWI/snowflake_dcm) project. This repo only
builds models inside them. Python tooling is managed with [uv](https://docs.astral.sh/uv/).

## Models

Source (Snowflake Marketplace share, read-only):
`CREDITDEBIT_TRANSACTIONS_FAST_FOOD_AND_QUICK_SERVICE_RESTAURANTS.SNOWFLAKE_MARKETPLACE.QSR_TRANSACTIONS_SAMPLE`

```
marketplace share
  ─▶ 10_BRONZE.EXT_STG          pass-through view
  ─▶ 20_SILVER.STAGE            hashing (datavault4dbt stage)
  ─▶ 20_SILVER.RAW_VAULT        hubs, links, satellites (Data Vault 2.0)
  ─▶ 20_SILVER.BUSINESS_VAULT   business rules (views)
  ─▶ 20_SILVER.DM_PREP          star schema, business column names (tables)
  ─▶ 30_GOLD.DATA_MARTS         consumer layer: select * views over 20_SILVER.DM_PREP
  ─▶ 30_GOLD.SEMANTIC_LAYER     semantic view + Cortex Agent (natural-language questions)
```

### 10_BRONZE

| Model                              | Relation (`"10_BRONZE".EXT_STG.…`)                                                                   | Type |
|------------------------------------|------------------------------------------------------------------------------------------------------|------|
| `ext_stg__qsr_transactions_sample` | `CREDITDEBIT_TRANSACTIONS_FAST_FOOD_AND_QUICK_SERVICE_RESTAURANTS__SNOWFLAKE_MARKETPLACE__QSR_TRANSACTIONS_SAMPLE` | view |

### 20_SILVER: Data Vault 2.0 with [datavault4dbt](https://www.datavault4dbt.com/)

```
                       card_account_l
             card_h ─────────────────── account_h
    card_holder_qsr_s     │
                          │
                  qsr_transaction_nl  (one row per transaction, payload = amount, location, store, category)
                   │              │
           merchant_h      payment_processor_h
      merchant_qsr_s       payment_processor_qsr_s
```

| Schema      | Model                       | Kind                  | Key / content                                             |
|-------------|-----------------------------|-----------------------|-----------------------------------------------------------|
| `STAGE`     | `stg__qsr_transactions`     | stage (table)         | hash keys `hk_*`, hash diffs `hd_*`, `ldts`, `rsrc`       |
| `RAW_VAULT` | `card_h`                    | hub                   | `CARD_ID`                                                 |
| `RAW_VAULT` | `account_h`                 | hub                   | `ACCOUNT_ID` (missing for ~2.7% of rows → unknown key)    |
| `RAW_VAULT` | `merchant_h`                | hub                   | `MERCHANT_ID` (0 = NO ENTITY)                             |
| `RAW_VAULT` | `payment_processor_h`       | hub                   | `PAYMENT_ID` (0 = NO ENTITY)                              |
| `RAW_VAULT` | `card_account_l`            | link                  | card ↔ account                                            |
| `RAW_VAULT` | `qsr_transaction_nl`        | non-historized link   | `TRANSACTION_ID` + card, merchant, payment processor      |
| `RAW_VAULT` | `card_holder_qsr_0_s` / `_s`| satellite v0 / v1     | card-holder profile (location, generation, spend metrics) |
| `RAW_VAULT` | `merchant_qsr_0_s` / `_s`   | satellite v0 / v1     | `MERCHANT_NAME`                                           |
| `RAW_VAULT` | `payment_processor_qsr_0_s` / `_s` | satellite v0 / v1 | `PAYMENT_NAME`                                         |

Design notes:

- **Transactions are a non-historized link.** `TRANSACTION_ID` is unique and the events
  never change, so they are stored once, with their attributes as payload, instead of a
  hub plus a satellite.
- **Merchant categories sit on the transaction**, not on the merchant. For `MERCHANT_ID = 0`
  (NO ENTITY) the category differs from row to row, so it describes the transaction.
- **`ldts` is the transaction timestamp.** The share has no load timestamp. Using the event
  time orders card-holder profile changes correctly (9,365 cards change profile in the
  data) and keeps `(hk, ldts)` unique in the satellites. Switch to a real load timestamp
  once the source provides one.
- **v0 satellites** are insert-only tables. **v1 satellites** are views that add `ledts`
  (load end date) and `IS_CURRENT`; query those.
- Hash keys are MD5 strings (`vars` in `dbt_project.yml`). Changing the hash settings
  changes every key and requires `dbt build --full-refresh`.
- datavault4dbt adds two ghost records (unknown `000…0` and error `fff…f`) to the stage,
  hubs and satellites. Everything downstream of the raw vault removes them with the
  `is_not_ghost_record()` macro (they are identified by `rsrc` = `SYSTEM` / `ERROR`).

### 20_SILVER.BUSINESS_VAULT: business rules (views)

| Model                    | Parent               | Business rules                                                                 |
|--------------------------|----------------------|--------------------------------------------------------------------------------|
| `qsr_transaction_bs`     | `qsr_transaction_nl` | `amount_signed` (merchant credits negative), `is_spend`, local time with fallback to `TRANSACTION_DATE`, local date / hour / weekday, `sales_channel` (In store / Remote / Unknown), most specific `merchant_category`, `UNKNOWN` currency → null |
| `card_holder_segment_bs` | `card_h`             | current profile only: `spend_tier` from average LTM spend (**placeholder thresholds** 1,000 / 3,000), `average_ticket` |

### Star schema: 20_SILVER.DM_PREP → 30_GOLD.DATA_MARTS

`20_SILVER.DM_PREP` holds the tables with business column names. It is still preparation,
so it lives in silver. `30_GOLD.DATA_MARTS` exposes each table as a `select *` view under
the same name, and consumers query only `DATA_MARTS`.

| DM_PREP / DATA_MARTS object | Grain                    | Keys                                                        |
|-----------------------------|--------------------------|-------------------------------------------------------------|
| `FCT_QSR_TRANSACTION`       | one row per transaction  | `transaction_key`, `card_key`, `merchant_key`, `payment_processor_key` |
| `DIM_CARD`                  | one row per card         | `card_key` (current card-holder profile, account, spend tier) |
| `DIM_MERCHANT`              | one row per merchant     | `merchant_key`                                              |
| `DIM_PAYMENT_PROCESSOR`     | one row per processor    | `payment_processor_key`                                     |

The `*_key` columns are the Data Vault hash keys, so facts and dimensions join without lookups.

### 30_GOLD.SEMANTIC_LAYER: semantic view and Cortex Agent

| Object                | Model                                | Materialization | Built with |
|-----------------------|--------------------------------------|-----------------|------------|
| `SV_QSR_TRANSACTIONS` | `semantic_layer__qsr_transactions`   | `semantic_view` | [Snowflake-Labs/dbt_semantic_view](https://github.com/Snowflake-Labs/dbt_semantic_view) |
| `QSR_ANALYST_AGENT`   | `semantic_layer__qsr_analyst_agent`  | `cortex_agent`  | `macros/materializations/cortex_agent.sql` (this repo) |

- **Semantic view.** It joins the four `DATA_MARTS` views and defines the metrics
  `transaction_count`, `gross_sales`, `net_sales`, `average_ticket` and `unique_cards`,
  plus dimensions for time, channel, category, brand, location and card holder.
  Comments and synonyms are what Cortex Analyst reads, so keep them in business language.
  Query it in SQL:
  ```sql
  SELECT * FROM SEMANTIC_VIEW(
      "30_GOLD".SEMANTIC_LAYER.SV_QSR_TRANSACTIONS
      METRICS gross_sales, transaction_count
      DIMENSIONS merchants.merchant_name
  ) ORDER BY gross_sales DESC LIMIT 10;
  ```
- **Verified queries** (`AI_VERIFIED_QUERIES` in the semantic view) are questions with
  hand-checked SQL that Cortex Analyst reuses for similar questions. The four marked
  `ONBOARDING_QUESTION TRUE` are shown to users as starter questions.

  | Name                         | Question                                                        | Onboarding |
  |------------------------------|-----------------------------------------------------------------|------------|
  | `top_brands_by_gross_sales`  | Which 10 restaurant brands had the highest gross sales?         | yes |
  | `monthly_sales`              | What were the gross sales and number of transactions per month? | yes |
  | `average_ticket_by_channel`  | How does the average ticket differ between in-store and remote orders? | yes |
  | `gross_sales_by_generation`  | Which card-holder generation spends the most on QSR?            | yes |
  | `net_sales_by_category`      | What are the net sales by merchant category?                    |     |
  | `busiest_hours`              | What are the busiest hours of the day by number of transactions? |    |
  | `refund_share`               | What share of transactions and sales are refunds?               |     |
  | `top_payment_processors`     | Which payment processors handle the most transactions?          |     |

  Rules for adding one: write the SQL against the **logical** tables with a `__` prefix
  (`__transactions`, `__cards`, `__merchants`, `__payment_processors`), use only
  dimension and fact names defined in the semantic view, join on the exposed `*_key`
  dimensions, wrap the SQL in `$$ … $$`, and set `VERIFIED_AT` to the epoch seconds of the
  day you checked the result. `AI_SQL_GENERATION` holds general rules for Cortex Analyst
  (date range, USD, exclude `NO ENTITY` when ranking, never show keys).
- **Cortex Agent.** dbt_semantic_view does not create agents, so this repo adds a small
  `cortex_agent` materialization that runs `CREATE OR REPLACE AGENT … COPY GRANTS FROM
  SPECIFICATION $$<model body>$$`. The model body is the agent specification (YAML).
  Its analyst tool points at the semantic view with `ref()`, so dbt builds the
  semantic view first. Queries run on the dbt target warehouse (`DBT_WH`). The agent
  comment and display name are set under `config(meta=...)`.
- **Using the agent:** users need `USAGE` on the agent, `SELECT` on the semantic view,
  `USAGE` on the warehouse, and access to Cortex (the `SNOWFLAKE.CORTEX_USER` database
  role, which Snowflake grants to `PUBLIC` by default). No consumer role is set up yet.

## Repository layout

```
snowflake_dbt/
├── .github/
│   ├── workflows/dbt.yml           # CI/CD: secret scan → lint → compile → (approved) build
│   ├── actions/setup-dbt/action.yml # shared setup: uv, dbt deps, key file, SNOWFLAKE_* env
│   └── dependabot.yml              # weekly updates: uv packages, GitHub Actions
├── .pre-commit-config.yaml         # prek hooks (+ .yamlfmt.yaml, .yamllint.yaml)
├── .sqlfluff / .sqlfluffignore     # SQL style (dbt Labs style guide, jinja templater)
├── .gitleaks.toml                  # secret-scan rules (defaults + Snowflake account id)
├── dbt_project.yml                 # project config: database/schema per folder, quoting
├── profiles.yml                    # connection profile; values come from env vars
├── .env.example                    # template for .env (git-ignored)
├── macros/
│   ├── generate_schema_name.sql    # use custom schema names as-is (EXT_STG, ...)
│   ├── is_not_ghost_record.sql     # filter out datavault4dbt ghost records downstream
│   └── materializations/
│       └── cortex_agent.sql        # CREATE AGENT from a YAML spec model
├── models/
│   ├── 10_bronze/                  # → database "10_BRONZE"
│   │   └── ext_stg/                # → "10_BRONZE".EXT_STG
│   │       ├── _qsr_marketplace__sources.yml
│   │       ├── _ext_stg__models.yml
│   │       └── ext_stg__qsr_transactions_sample.sql
│   ├── 20_silver/                  # → database "20_SILVER"
│   │   ├── stage/                  # → "20_SILVER".STAGE      (datavault4dbt stage)
│   │   ├── raw_vault/              # → "20_SILVER".RAW_VAULT  (hubs/, links/, satellites/)
│   │   ├── business_vault/         # → "20_SILVER".BUSINESS_VAULT
│   │   └── dm_prep/                # → "20_SILVER".DM_PREP    (tables, business column names)
│   └── 30_gold/                    # → database "30_GOLD"
│       ├── data_marts/             # → "30_GOLD".DATA_MARTS  (select * views)
│       └── semantic_layer/         # → "30_GOLD".SEMANTIC_LAYER (semantic view, Cortex Agent)
├── packages.yml / package-lock.yml # datavault4dbt, dbt_utils, dbt_semantic_view (`dbt deps`)
├── setup/
│   ├── 00_bootstrap_dbt.example.sql   # one-time Snowflake setup (template, committed)
│   └── 00_bootstrap_dbt.sql           # your filled-in copy (git-ignored)
└── pyproject.toml / uv.lock        # uv-managed tooling (dbt-core, dbt-snowflake)
```

## Conventions

- **Folder = location.** `models/<NN_layer>/<schema>/` builds into `"<NN_LAYER>".<SCHEMA>`,
  configured in `dbt_project.yml`. Every model must sit in a schema subfolder with
  `+schema` set, or it falls back to the profile schema (`EXT_STG`). Example for a new
  silver schema:
  ```yaml
  "20_silver":
    +database: 20_SILVER
    core:
      +schema: CORE
  ```
  The schema must exist (define it in snowflake_dcm), or `TECH_ROLE__DBT` creates it on first run.
- **Schema names are used as-is.** `macros/generate_schema_name.sql` overrides dbt's
  default `<target_schema>_<custom_schema>` naming.
- **Database names are quoted.** `quoting.database: true` is required because the
  names start with a digit. Schemas and identifiers stay unquoted (upper case).
- **Model names** are `<schema>__<entity>.sql` in bronze and stage, and `alias` sets the
  Snowflake object name. Raw vault models follow the datavault4dbt naming: `<entity>_h`
  (hub), `<a>_<b>_l` (link), `<event>_nl` (non-historized link), `<entity>_<source>_0_s`
  (satellite v0) and `<entity>_<source>_s` (satellite v1). Hash keys are `hk_<model>`
  and hash diffs are `hd_<satellite>`. Business vault models end in `_bs` (computed
  satellite). Star-schema models are `dm_prep__<object>` (silver) and
  `data_marts__<object>` (gold), both aliased to the same `<OBJECT>` name (e.g. `DIM_CARD`)
  in their own schema.
- **Silver/gold split:** column renaming and all logic happen in `20_SILVER.DM_PREP` (tables).
  `DATA_MARTS` stays `select *` views only, so consumers have a stable interface.
- **Bronze views** are pass-through, with an explicit column list and no transformations.
- **EXT_STG view names** are `<DATABASE>__<SCHEMA>__<TABLE>` of the source object, set with
  `alias`, so every view traces back to exactly one source table.

## Prerequisites

- [uv](https://docs.astral.sh/uv/getting-started/installation/)
- snowflake_dcm deployed, so `TECH_ROLE__DBT`, `DBT_WH` and every schema dbt builds into exist:
  `"10_BRONZE".EXT_STG`, `"20_SILVER".STAGE` / `RAW_VAULT` / `BUSINESS_VAULT` / `DM_PREP`,
  `"30_GOLD".DATA_MARTS` / `SEMANTIC_LAYER`. Deploy DCM **before** the first
  `dbt build`, or dbt creates missing schemas under `TECH_ROLE__DBT` and the DCM deploy then
  conflicts with them.
- The marketplace listing *Credit/Debit Transactions – Fast Food and Quick Service
  Restaurants* added to the account as the database
  `CREDITDEBIT_TRANSACTIONS_FAST_FOOD_AND_QUICK_SERVICE_RESTAURANTS`
- `ACCOUNTADMIN` access, for the one-time setup only

```bash
uv sync
uv run dbt --version
uv run --env-file .env dbt deps     # installs datavault4dbt, dbt_utils, dbt_semantic_view
```

All versions are pinned exactly (`dbt-core`, `dbt-snowflake`, `snowflake-connector-python`
in `dependencies`; `prek`, `sqlfluff`, `yamllint` in the `dev` group) and locked in `uv.lock`.
Dependabot opens weekly PRs against `main`. It skips `snowflake-connector-python` 5.x, which
dbt-snowflake 1.12 does not support.

### Pre-commit hooks

```bash
uv run prek install            # once per clone
uv run prek run --all-files    # run all hooks on the whole repo
```

`.pre-commit-config.yaml` (same hooks as snowflake_dcm, plus SQL): whitespace / end-of-file /
line-ending fixes, YAML and TOML syntax, merge-conflict markers, large files (> 1 MB),
**private keys**, `uv lock`, **`sqlfluff fix`**, `yamlfmt` and `yamllint --strict`.

**SQL style** follows the [dbt Labs SQL style guide](https://docs.getdbt.com/best-practices/how-we-style/2-how-we-style-our-sql)
([`.sqlfluff`](.sqlfluff)): lowercase keywords, identifiers and functions, trailing
commas, 4-space indent, explicit aliases, max 120 characters per line. The hook uses the
**jinja templater**, so it needs no Snowflake connection, and fixes only layout,
capitalisation and Jinja spacing; dbt builtins are stubbed and project macros are loaded
from `macros/`. [`.sqlfluffignore`](.sqlfluffignore) skips the datavault4dbt stage and
raw vault (one macro call each) and the semantic layer (semantic view / agent DSL).

```bash
uv run sqlfluff lint models          # check
uv run sqlfluff fix models           # fix (the hook does this on commit)
```

## One-time setup

### 1. Key pair for the dbt service user

```bash
mkdir -p ~/.snowflake/keys
openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -nocrypt \
  -out ~/.snowflake/keys/snowflake_trial_dbt_rsa_key.p8
openssl rsa -in ~/.snowflake/keys/snowflake_trial_dbt_rsa_key.p8 -pubout \
  -out ~/.snowflake/keys/snowflake_trial_dbt_rsa_key.pub
chmod 600 ~/.snowflake/keys/snowflake_trial_dbt_rsa_key.p8
```

### 2. Snowflake setup

```bash
cp setup/00_bootstrap_dbt.example.sql setup/00_bootstrap_dbt.sql
grep -v -- '-----' ~/.snowflake/keys/snowflake_trial_dbt_rsa_key.pub | tr -d '\n'; echo
```

Paste the key into `setup/00_bootstrap_dbt.sql`, then run the script as `ACCOUNTADMIN`
**after** `snow dcm deploy`. It creates the service user `TECH_USER__DBT` with role `TECH_ROLE__DBT`,
and grants `IMPORTED PRIVILEGES` on the marketplace database to `TECH_ROLE__DBT`.

### 3. Local environment

```bash
cp .env.example .env    # fill in the account identifier and the absolute key path
uv run --env-file .env dbt debug
```

## Daily use

```bash
uv run --env-file .env dbt build                 # run models + tests
uv run --env-file .env dbt run   -s ext_stg      # only models in the ext_stg folder
uv run --env-file .env dbt test  -s source:qsr_marketplace
uv run --env-file .env dbt docs generate && uv run --env-file .env dbt docs serve
```

## CI/CD (GitHub Actions)

[`.github/workflows/dbt.yml`](.github/workflows/dbt.yml):

| Trigger                     | Secret scan | Lint (prek) | `dbt parse` + `dbt compile` | `dbt build` |
|-----------------------------|-------------|-------------|-----------------------------|-------------|
| Push to any branch ≠ `main` | ✓           | ✓           | ✓                           | –           |
| Pull request                | ✓           | ✓           | ✓ (not for forks: no secrets) | –         |
| Push to `main`              | ✓           | ✓           | ✓                           | ✓ after compile is green **and** manual approval |

Stages run in this order, and a failed stage blocks every later one.

- **Branches and PRs never write to Snowflake.** `dbt compile` only renders SQL and reads
  metadata. Only `main` runs `dbt build`.
- **Lint** runs all prek hooks, including `sqlfluff`, so CI enforces the SQL style too.
- **Secret scan**: gitleaks over the full git history with [`.gitleaks.toml`](.gitleaks.toml)
  (default rules plus real Snowflake account identifiers), output redacted.
- **Manual approval**: GitHub Environment `snowflake-trial` with required reviewers. The
  build job waits for **Review deployments → Approve and deploy**.
- **No artifacts are uploaded.** dbt logs contain the account identifier, and artifacts of a
  public repo are downloadable by anyone. The job summary shows the `dbt build` result line.

### One-time setup

1. **CI key for the dbt service user**, in its second key slot, so the local key never
   leaves your machine:
   ```bash
   openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -nocrypt \
     -out ~/.snowflake/keys/snowflake_trial_dbt_ci_rsa_key.p8
   openssl rsa -in ~/.snowflake/keys/snowflake_trial_dbt_ci_rsa_key.p8 -pubout \
     -out ~/.snowflake/keys/snowflake_trial_dbt_ci_rsa_key.pub
   ```
   ```sql
   ALTER USER TECH_USER__DBT SET RSA_PUBLIC_KEY_2 = '<public key body, no BEGIN/END lines>';
   ```
2. **Secrets**, under both *Settings → Secrets and variables → **Actions*** and
   ***Dependabot*** (Dependabot PRs don't see Actions secrets):

   | Secret                      | Value                                                  |
   |-----------------------------|--------------------------------------------------------|
   | `SNOWFLAKE_ACCOUNT`         | account identifier, `<ORGNAME>-<ACCOUNTNAME>`          |
   | `SNOWFLAKE_DBT_PRIVATE_KEY` | full content of `snowflake_trial_dbt_ci_rsa_key.p8`, including the BEGIN/END lines |

3. **Environment** `snowflake-trial` (*Settings → Environments*): **Required reviewers** =
   you, **Deployment branches** = `main`.
4. **Protect `main`** (*Settings → Rules → Rulesets*): block force pushes and deletions,
   require a PR, and require the checks `Secret scan (gitleaks)`, `Lint (prek)` and
   `dbt compile`.

## Security notes

- `profiles.yml` holds no secrets. The account, user and key path come from `.env`,
  which is git-ignored.
- `setup/00_bootstrap_dbt.sql` is git-ignored. Commit changes to the `.example.sql` instead.
- Private keys live under `~/.snowflake/keys/` and never in this repository.
- `*.csv` is git-ignored so that marketplace sample exports are not redistributed.
