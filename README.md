# Sydney Airbnb & Census ELT Pipeline

A production-style ELT pipeline that ingests Sydney Airbnb listings and 2016 Australian Census data, models them through a Medallion (Bronze/Silver/Gold) architecture in Postgres using **Apache Airflow** and **dbt**, and answers a set of business questions about rental performance and local demographics.

![Pipeline overview](docs/images/fig1-workflow-diagram.png)
*High-level workflow: CSVs → Airflow → Postgres (Bronze → Silver → Gold via dbt) → analysis in DBeaver.*

## Overview

Airbnb listing data (Sydney, May 2020 – April 2021) is combined with 2016 Census demographic and housing data at the Local Government Area (LGA) level to explore questions like revenue per host, rental density, and how listing performance correlates with local population characteristics.

**Key objectives**
- **Data Ingestion** — automate extraction/loading of Airbnb + Census CSVs into a Bronze schema with Airflow
- **Data Cleaning & Transformation** — standardise and clean data in a dbt Silver layer
- **Data Aggregation** — build Gold-layer star schema tables and datamart views
- **Analytics** — ad-hoc SQL analysis answering specific business questions

## Repo structure

```
.
├── dag.py            # Airflow DAG — initial Bronze load (LGA/Census reference tables + first Airbnb file)
├── dbt-repo/          # dbt project: Bronze → Silver (snapshots) → Gold (star schema + datamarts)
├── part_1.sql         # Part 1 supporting SQL for the initial raw load into Postgres
├── part_4.sql         # Part 4 ad-hoc analysis queries
└── docs/images/       # Diagrams and screenshots referenced in this README
```

## Data sources

**Airbnb listings** — monthly CSV snapshots of Sydney listings (May 2020 – Apr 2021), ~33k–38k records per month, covering host details, pricing, availability, and reviews.

**Census (2016, NSW LGAs)**
| Table | Description |
|---|---|
| `NSW_LGA_CODE` | LGA code ↔ LGA name mapping |
| `NSW_LGA_SUBURB` | Suburb ↔ LGA mapping |
| `2016Census_G01_NSW_LGA` | Population by sex/age, Indigenous status, birthplace, language, citizenship, education, dwelling type |
| `2016Census_G02_NSW_LGA` | Medians/averages — age, mortgage, income, rent, household size, persons per bedroom |

## Part 1 — Airflow: initial raw load (`dag.py`, `part_1.sql`)

`dag.py` loads the first batch of reference and fact data into a Postgres **Bronze** schema:

- Reference tables (`NSW_LGA_CODE`, `NSW_LGA_SUBURB`, Census `G01`/`G02`) load first, followed by the initial Airbnb listings file, so downstream joins have reference data available.
- Each task checks for its source CSV before running; missing files are logged and skipped rather than failing the DAG.
- Airbnb columns are read as strings to sidestep pandas type-inference issues, tables are truncated before each load to avoid duplicates, and inserts use `execute_values` for batch performance. Processed files are archived after load.

![Airflow DAG](docs/images/fig2-airflow-dag.png)
*DAG graph — reference tables load in parallel, then feed into the Airbnb listings load.*

## Part 2 — dbt: Medallion warehouse (`dbt-repo/`)

**Bronze** — raw Airflow-loaded tables, unmodified except for a generated surrogate key (`listing_id` + `scraped_date`) for downstream tracking.

**Silver** — cleaning + snapshots:
- `listing_info_snapshot` (timestamp strategy on `scraped_date`), `property_info_snapshot` and `host_info_snapshot` (check strategy) preserve historical change, enabling SCD2 logic in Gold.
- Cleaning includes consistent price decimals, standardised LGA naming/coding, removal of records with bad/missing `scraped_date`, and de-duplication.
- Sensible defaults for missing values (e.g. review scores → 0, `has_availability` → `f`, nullified categorical fields where appropriate).

**Gold** — star schema (fact tables hold IDs + metrics only; dimensions hold descriptive attributes) plus three datamart views:

| View | Grain | Purpose |
|---|---|---|
| `dm_listing_neighbourhood` | listing neighbourhood × month | pricing, occupancy, revenue, superhost rate trends by neighbourhood |
| `dm_property_type` | property type × room type × accommodates × month | performance by listing configuration |
| `dm_host_neighbourhood` | host neighbourhood (LGA) × month | host counts and revenue by geography |

![dbt lineage](docs/images/fig3-dbt-lineage.png)
*Full dbt DAG: Bronze sources → Silver snapshots/cleaning → Gold facts, dimensions and datamarts.*

## Part 3 — Loading the remaining data

With Bronze/Silver/Gold designed and working in Part 2, this stage was about safely promoting the pipeline from development to production and backfilling the rest of the Airbnb history.
 
**Dev/staging first.** The dbt project was pointed at a set of staging schemas (`dbt_ssaito_bronze`, `dbt_ssaito_silver`, `dbt_ssaito_gold` in the original build — rename to suit your own project) so models, transformations, and snapshots could be validated without touching production data or tables anyone else depends on.
 
**Schema collision with Airflow.** One issue surfaced during this validation: Airflow had already created a `bronze` schema in Postgres to hold its raw loads, and dbt's own default target schema was also named `bronze`. Running dbt in that configuration caused it to attempt to overwrite the Airflow-managed Bronze tables. This was resolved by giving the dbt-managed schemas their own distinct names (`dbt_bronze`, `dbt_silver`, `dbt_gold`) so the two tools never write to the same schema, even though they share the same physical Postgres instance.
 
![Postgres schemas](docs/images/fig4-postgres-schemas.png)
*Staging (`dbt_ssaito_*`) and production (`dbt_bronze`/`dbt_silver`/`dbt_gold`) schemas coexisting alongside Airflow's own `bronze` schema.*
 
**Promotion to production.** Once models and snapshots ran cleanly in staging, the same dbt project was deployed against the production schemas, which hold the final tables and views used for analysis — the Gold star schema (`g_dim_host`, `g_dim_property`, `g_facts_listing`) and the three datamart views described in Part 2.
 
![Gold layer tables](docs/images/fig5-gold-layer-tables.png)
*Gold layer star schema and datamart views, mirrored consistently across staging and production.*
 
**Incremental backfill.** The remaining eleven Airbnb monthly files (June 2020 → April 2021) were loaded one at a time, in chronological order, rather than all at once. Loading month-by-month makes it possible to confirm each snapshot captures changes correctly before moving on, and keeps the SCD2 history in Silver/Gold accurate as listings, hosts, and properties change over time.
 
![dbt production runs](docs/images/fig6-dbt-production-runs.png)
*Production run history — each run corresponds to one monthly Airbnb file being processed through Bronze → Silver → Gold, all completing successfully.*

## Part 4 — Ad-hoc analysis (`part_4.sql`)

Five business questions were explored against the Gold datamarts:

1. **Demographics of top vs. bottom performing LGAs** — top-performing LGAs (e.g. Mosman) skew toward smaller, higher-income households with a higher proportion of Australian citizens; bottom performers have larger populations but lower incomes rather than fewer residents.
2. **Median age vs. revenue per active listing** — a moderate positive correlation (~0.32) between a neighbourhood's median age and average listing revenue.
3. **Best listing configuration by top neighbourhood** — "Entire Apartment" listings dominate everywhere; optimal `accommodates` varies by area (2-person in Mosman/Woollahra/Waverley, 4-person in Northern Beaches/Hunters Hill).
4. **Multi-listing host concentration** — ~81% of multi-listing hosts keep all listings within a single LGA rather than spreading across areas.
5. **Mortgage coverage from a single listing** — the share of single-listing hosts whose 12-month estimated revenue covers the annualised median LGA mortgage repayment ranges from ~62% (Mosman) down to ~30% (Camden), tracking closely with LGA affluence.

![Median age vs revenue](docs/images/fig7-median-age-vs-revenue.png)

![Mortgage coverage by LGA](docs/images/fig8-mortgage-coverage-by-lga.png)

## Tech stack

- **Apache Airflow** — orchestration of the initial Bronze load
- **Postgres** — central warehouse (Bronze / Silver / Gold schemas)
- **dbt (Cloud)** — transformations, snapshots (SCD2), star schema, datamarts
- **DBeaver** — ad-hoc SQL analysis

## Known limitations

- Some source files contain scraped dates outside their nominal month (e.g. the July 2020 file includes some September dates); these were not filtered out and could introduce minor inconsistencies in time-based analysis. A validation step to enforce file-month/`scraped_date` alignment would be a natural next step.

## Getting started

1. Stand up Postgres and point Airflow + dbt profiles at it.
2. Place source CSVs where `dag.py` expects them and trigger the DAG to populate Bronze.
3. Run `dbt snapshot && dbt run` inside `dbt-repo/` to build Silver and Gold.
4. Use `part_1.sql` / `part_4.sql` for the raw-load helper queries and ad-hoc analysis respectively.

## Key learnings
 
- **Keep orchestration and transformation tools in separate namespaces.** Airflow and dbt sharing a Postgres instance is fine, but letting them share a schema name isn't — the `bronze` naming collision in Part 3 was a good reminder to namespace explicitly rather than rely on defaults.
- **Read messy source columns as strings first, cast later.** Letting pandas infer types straight from the Airbnb CSVs caused inconsistent typing across monthly files; reading everything as strings into Bronze and doing controlled casting in Silver avoided silent data corruption.
- **Snapshots are the right tool for slowly changing dimensions, but the strategy matters.** A timestamp strategy (keyed off `scraped_date`) suited the listing snapshot, where a new scrape genuinely means a new state to capture. A check strategy suited host/property snapshots, where changes are inferred by comparing field values rather than trusting a timestamp — using the wrong strategy in either direction would have either missed changes or created spurious history.
- **Idempotent loads matter as much as the loads themselves.** Truncating target tables before each Airflow load, and archiving processed files afterward, made re-runs safe and prevented duplicate records without needing more complex upsert logic at this stage.
- **Load incrementally and validate as you go.** Backfilling month-by-month rather than all at once made it possible to catch data issues (like the July 2020 file's mismatched scraped dates) early, and confirmed the SCD2 logic in Silver/Gold behaved correctly before trusting a full year of history.
- **Demographic context changes how you read "performance."** Revenue-per-listing numbers look very different once mapped against Census income, household size, and citizenship data — a plain revenue ranking would have missed the relationship between LGA affluence and both listing performance and hosts' ability to cover mortgage repayments.
- **Data validation gaps compound downstream.** Not filtering out-of-range `scraped_date` values (Part 4 conclusion) was a small oversight in isolation, but it's exactly the kind of gap that quietly skews time-based aggregates — worth catching at the Bronze/Silver boundary rather than after Gold is built.