# MetroEats Analytics — dbt Star Schema Pipeline (ALY6600 Final Project Milestone 3)

This dbt project builds the MetroEats star schema in BigQuery (`parabolic-eon-481321-m3.m3_metroeats`) from the five raw operational tables in `parabolic-eon-481321-m3.aly6600_2`.

## 1. Layer Structure & Boundaries
All models use `{{ source('metroeats_raw', ...) }}` only in staging and `{{ ref(...) }}` everywhere downstream.

- **Staging (`models/staging/`, `view`)**: `stg_customers`, `stg_restaurants`, `stg_menu_items`, `stg_drivers`, `stg_orders`. Handles type casting, whitespace trimming, casing standardization (`order_status`, `payment_method`, `cuisine`, `item_category`), 5-digit ZIP zero-padding, deterministic `line_no`, outlier flagging (`quantity = 99`), and duplicate restaurant flagging.
- **Snapshot (`snapshots/`, `table`)**: `snap_customers` tracks SCD Type 2 history on `loyalty_tier`, `city`, `state`, and `zip_code` using `strategy='check'` keyed by `customer_id`. `fp_customers` has only `signup_date` and no `updated_at` timestamp, so `strategy='timestamp'` cannot detect attribute changes.
- **Intermediate (`models/intermediate/`, `view`)**:
  - `int_order_lines_reconciled`: generates `order_line_key`, derives `date_key`, computes `net_line_total`, flags `is_first_order_line` for order-level tip rollups, and flags `has_raw_city_conflict` against `stg_customers`.
  - `int_date_spine`: generates the daily calendar from the observed order date bounds and flags `is_partial_month` for February 2025 (data ends February 4, 2025).
- **Marts (`models/marts/`, `table`)**:
  - Dimensions: `dim_customer` (200 rows, Type 2 columns included), `dim_restaurant` (42 rows), `dim_item` (150 rows), `dim_driver` (30 rows), `dim_date` (401 rows).
  - Fact: `fct_order_lines` (5,011 rows at one row per order line item, with `order_id`, `line_no`, `order_status`, and `payment_method` retained as degenerate dimensions).

## 2. Data Quality Tests
Annotated tests in `models/staging/staging.yml`, `models/intermediate/intermediate.yml`, `snapshots/snapshots.yml`, `models/marts/marts.yml`, and `tests/` cover `unique`, `not_null`, `accepted_values`, `relationships`, and two custom SQL business rules (`assert_gross_line_total_matches_price_times_qty.sql` and `assert_order_tip_consistent_within_order.sql`).

## 3. Running the Pipeline
Because `snap_customers` reads from `stg_customers` and feeds `dim_customer` with zero `source()` calls outside staging, run `dbt build` on a fresh schema (or `dbt run --select staging` before the first `dbt snapshot`):
```bash
dbt debug
dbt build
dbt snapshot
dbt run
dbt test
dbt docs generate
```
