# MetroEats Analytics — End-to-End Star Schema, dbt Pipeline & BI Capstone

**Course:** ALY6600 — Data Warehousing and Querying (Fall 2026)  
**Author:** Yi Zhang  
**Warehouse:** Google BigQuery (`parabolic-eon-481321-m3.m3_metroeats`)  
**Repository:** https://github.com/benjaminzhang2048/aly6600-fp-metroeats-dbt  
**Recorded Presentation:** https://drive.google.com/file/d/1UfmwiuY-v6rcZyYs6-zGNiRbES_no9ya/view?usp=drive_link  

---

## 1. Project Overview

MetroEats is an online food-delivery marketplace operating across nine US cities (Austin, Seattle, Chicago, Miami, Boston, San Francisco, Phoenix, Portland, and Denver). Across the term, this project turned five raw, denormalized CSV exports into a verified analytical platform:

1. **Milestone 1 (Profiling & 3NF):** Profiled raw anomalies and normalized the extract into six 3NF tables (`m1_orders_3nf`, `m1_order_lines_3nf`, `m1_customers_3nf`, `m1_restaurants_3nf`, `m1_items_3nf`, and `m1_drivers_3nf`).
2. **Milestone 2 (Analytical SQL):** Answered operational and revenue questions in BigQuery SQL while preserving raw missingness (`NULL` tips/discounts) and partial-month caveats.
3. **Milestone 3 (Dimensional Modeling & dbt):** Designed a Kimball star schema at order-line grain (`fct_order_lines` + 5 dimensions, including SCD Type 2 on `dim_customer`), implemented it in a layered dbt project (`PASS=13` models, `PASS=51` tests, `0` errors), and validated window-function queries against it.
4. **Milestone 4 (BI Dashboard & Defense):** Connected an interactive Tableau Desktop workbook to the BigQuery star schema exports (`m3_metroeats`), surfacing revenue, commission margin, city cancellation risk, and loyalty behavior for business stakeholders.

---

## 2. Data Sources

All five raw source tables live in BigQuery under `parabolic-eon-481321-m3.aly6600_2` (declared in `models/staging/staging.yml` as source `metroeats_raw`):

| Source Table | Raw Rows | Natural Key | Key Data Quality Findings from Profiling |
|---|---:|---|---|
| `fp_orders` | 5,011 | `(order_id, derived line_no)` | Mixed grain across 2,600 orders; 5 casing variants of `order_status`/`payment_method`; 15 casing variants of `item_category`; 62 `quantity = 99` outlier rows totaling `$74,916.27`; 782 blank discounts; 898 blank tip lines (460 orders); Customer 5 order `100089` has conflicting raw city values (Round Rock vs. Austin); 4,883 item-to-restaurant mismatches against `fp_menu_items`; trailing partial month ends February 4, 2025. |
| `fp_customers` | 200 | `customer_id` | 4-digit ZIP codes missing leading zeros (`02116` etc.); 130 missing emails and 130 missing phones; `signup_date` present but no `updated_at` column. |
| `fp_restaurants` | 42 | `restaurant_id` | Lowercase `'sushi'` on row 42; includes 2 duplicate restaurant listings (rows 41–42) with zero orders that were absent from `fp_orders`. |
| `fp_menu_items` | 150 | `item_id` | Standardizes `item_category` casing and holds catalog `base_price` for deriving `price_tier` (`Budget < $10`, `Standard $10–$20`, `Premium >= $20`). |
| `fp_drivers` | 30 | `driver_id` | Clean 30-driver roster across `Car`, `Scooter`, and `Bike` with `Active` and `Inactive` statuses. |

---

## 3. Dimensional Model (Kimball Four-Step)

### Kimball Design Summary

| Step | Implementation in `m3_metroeats` | Design Reasoning |
|---|---|---|
| **1. Business Process** | Customer food-delivery ordering and fulfillment | Tracks checkout line items, pricing, discounts, driver assignment, and order status (`delivered` vs. `cancelled`). |
| **2. Grain** | **One row in `fct_order_lines` per menu item line (`order_id`, `line_no`)** | Matches line-level `item_id`, `unit_price`, `quantity`, and line `discount_amount` (which varies inside 1,322 orders). A coarser order-level grain hides item-category and price-tier analysis; a finer modifier/GPS-ping grain does not exist in source data. |
| **3. Dimensions & Context** | `dim_customer` (Who, 200 rows), `dim_restaurant` (Where/Partner, 42 rows), `dim_item` (What, 150 rows), `dim_driver` (Fulfillment, 30 rows), `dim_date` (When, 401 rows) | Flat dimensions without snowflaking; `order_id`, `line_no`, `order_status`, and `payment_method` stay on `fct_order_lines` as degenerate dimensions to avoid an unnecessary junk dimension for two small codes. |
| **4. Facts & Additivity** | **Additive:** `quantity`, `gross_line_total`, `discount_amount`, `net_line_total`<br>**Semi-additive:** `order_tip` (repeats per line, additive only across distinct orders via `is_first_order_line = TRUE` or `GROUP BY order_id`)<br>**Non-additive:** `unit_price` | Preserves raw `NULL` values on blank `discount_amount` and `order_tip` instead of imputing `0`, so tip averages are calculated strictly over recorded-tip orders. |

### Warehouse Tables Built in `m3_metroeats`

| Model | Materialization | Rows | Primary Key | Role |
|---|---|---:|---|---|
| `fct_order_lines` | BigQuery Table | 5,011 | `order_line_key` | Central fact table with 5 dimension FKs, 4 DDs, measures, and audit flags (`is_first_order_line`, `is_quantity_outlier`, `has_raw_city_conflict`) |
| `dim_customer` | BigQuery Table | 200 | `customer_key` | SCD Type 2 customer dimension built from `snap_customers` |
| `dim_restaurant` | BigQuery Table | 42 | `restaurant_key` | Partner restaurant attributes, standardized cuisine, commission rate, duplicate flag |
| `dim_item` | BigQuery Table | 150 | `item_key` | Menu catalog item, standardized `item_category`, catalog `base_price`, `price_tier` |
| `dim_driver` | BigQuery Table | 30 | `driver_key` | Driver fleet attributes, `vehicle_type`, `region`, `driver_status` |
| `dim_date` | BigQuery Table | 401 | `date_key` | Daily calendar spine from min to max order date with `is_partial_month` flag |

---

## 4. Slowly Changing Dimension (SCD) Decisions

Attribute-level SCD policies were decided based on whether historical attribution changes business metrics:

| Dimension | Attribute(s) | SCD Type | Rationale & Business Consequence |
|---|---|---|---|
| `dim_customer` | `loyalty_tier`, `city`, `state`, `zip_code` | **Type 2** | Tier upgrades (`Bronze` -> `Gold`) and customer moves alter loyalty and regional revenue attribution. Expiring old rows (`effective_date`, `expiration_date`, `is_current`) keeps past orders tied to the tier/city active at checkout rather than rewriting history. |
| `dim_customer` | `first_name`, `last_name`, `email`, `phone` | Type 1 | Contact fixes overwrite in place because old phone numbers/typos carry no analytical value. |
| `dim_customer` | `signup_date` | Type 0 | Original account creation date is immutable. |
| `dim_restaurant` | `restaurant_name`, `cuisine`, `commission_rate`, `is_active`, location | Type 1 | Fixes casing anomalies (`sushi` on row 42). *Note:* `commission_rate` is a strong Type 2 candidate if future source feeds include contract effective timestamps. |
| `dim_item` | `item_name`, `item_category`, `base_price`, `price_tier` | Type 1 / Derived | Displays current catalog grouping; actual historical unit prices are already locked on `fct_order_lines.unit_price`. |
| `dim_driver` | `driver_name`, `vehicle_type`, `region`, `driver_status` (`hire_date` Type 0) | Type 1 / Type 0 | Tracks current operational fleet status while keeping `hire_date` fixed. |
| `dim_date` | All calendar columns | Type 0 | Calendar attributes are fixed, except `is_partial_month` which recomputes on load. |

**Snapshot Strategy Choice (`snapshots/snap_customers.sql`):**  
`snap_customers` uses `strategy='check'` on `['loyalty_tier', 'city', 'state', 'zip_code']` keyed by `customer_id`, reading from `ref('stg_customers')`. Because `fp_customers` contains only `signup_date` and lacks an `updated_at` timestamp column, `strategy='timestamp'` cannot detect attribute updates in this feed.

---

## 5. dbt Pipeline Architecture & Lineage (DAG)

The project enforces strict layer boundaries with `{{ source() }}` allowed only inside `models/staging/` and `{{ ref() }}` used everywhere downstream:

1. **Staging (`models/staging/`, materialized as BigQuery views):**  
   `stg_customers`, `stg_restaurants`, `stg_menu_items`, `stg_drivers`, `stg_orders`. Standardizes casing (`LOWER`/`INITCAP`), trims text, zero-pads 5-digit ZIP codes, generates deterministic `line_no`, leaves blank tips/discounts as `NULL`, and adds non-destructive quality flags (`is_quantity_outlier`, `is_duplicate_listing`).
2. **Snapshots (`snapshots/`, materialized as a BigQuery table):**  
   `snap_customers` builds the SCD Type 2 version history on top of `stg_customers`.
3. **Intermediate (`models/intermediate/`, materialized as BigQuery views):**  
   - `int_order_lines_reconciled`: Generates surrogate `order_line_key`, derives `date_key` (`YYYYMMDD`), calculates `net_line_total`, flags `is_first_order_line` for order-level tip aggregation, and compares checkout city to `stg_customers` (`has_raw_city_conflict`).  
   - `int_date_spine`: Builds continuous calendar rows and marks `is_partial_month = TRUE` for incomplete February 2025 (orders stop on February 4).
4. **Marts (`models/marts/`, materialized as BigQuery tables):**  
   Builds `dim_customer`, `dim_restaurant`, `dim_item`, `dim_driver`, `dim_date`, and `fct_order_lines` with zero hardcoded source table names.

![dbt Docs Lineage Graph](docs/images/01_dag_lineage.png)

---

## 6. Testing Strategy & Data Quality Guarantees

All **51 dbt tests** (`unique`: 13, `not_null`: 23, `accepted_values`: 7, `relationships`: 5, custom SQL: 2, plus 1 snapshot `unique`/`not_null` pair) pass with **0 warnings and 0 errors** (`dbt test`):

| Test Category (Count) | Target Models & Columns | Downstream Consequence Prevented |
|---|---|---|
| `unique` (13) & `not_null` (23) | All 6 mart PKs, staging PKs, `snap_customers.dbt_scd_id`, all 5 fact FKs, `order_id`, `gross_line_total`, `quantity` | Prevents dimension join fan-out (which multiplies `gross_line_total` and inflates revenue) and prevents BI inner joins from silently dropping orders on NULL FKs. Blank `discount_amount` and `order_tip` intentionally omit `not_null`. |
| `accepted_values` (7) | `order_status`, `payment_method`, `loyalty_tier`, `item_category`, `driver_status` | Catches upstream casing regressions (e.g., `Delivered` vs `delivered` or 15 item-category casings) before `WHERE order_status = 'delivered'` drops revenue. |
| `relationships` (5) | All 5 FKs on `fct_order_lines` pointing to `dim_customer`, `dim_restaurant`, `dim_item`, `dim_driver`, `dim_date` | Guarantees 100% referential integrity across all 5,011 fact rows and five dimension tables. |
| `assert_gross_line_total_matches_price_times_qty.sql` | `fct_order_lines` (`unit_price`, `quantity`, `gross_line_total`) | Rejects non-positive quantities/prices or arithmetic drift exceeding `$0.01`, protecting line totals even on `quantity = 99` rows. |
| `assert_order_tip_consistent_within_order.sql` | `fct_order_lines` (`order_id`, `is_first_order_line`, `order_tip`) | Ensures every order has exactly one `is_first_order_line = TRUE` flag and consistent tip amounts across lines, preventing tip double-counting. |

---

## 7. BI Dashboard & Highlighted Business Insight

The interactive Tableau dashboard (`milestone4_submission/ALY6600_Milestone4_MetroEats_Dashboard_Yi_Zhang.twbx`) connects directly to the six star-schema mart tables exported from `parabolic-eon-481321-m3.m3_metroeats`. It filters out the 62 `quantity = 99` outlier rows from sales totals, excludes incomplete February 2025 from the monthly trend (`is_partial_month = FALSE`), and provides three global interactive dimension filters (`City`, `Cuisine`, `Loyalty Tier`).

![MetroEats Executive Dashboard](docs/images/01_tableau_dashboard_full.png)

### Four Dashboard Views & Business Questions

1. **Monthly Gross Sales Trajectory:** *How does clean delivered GMV evolve across complete calendar months?*  
   Cumulative clean delivered gross sales across the 13 complete months (Jan 2024 – Jan 2025) reached **$85,616.99** (`$86,176.19` including the 4-day Feb 2025 tail across **2,303 delivered orders**). Monthly sales dipped to **$5,722** in June 2024, peaked in August 2024 at **$7,545 (+19.1% MoM)**, and recovered in January 2025 to **$6,895 (+11.8% MoM)**.
2. **Highlighted Non-Obvious Insight — Cuisine GMV vs. Platform Commission:** *Do top-selling cuisines maximize platform commission revenue?*  
   **Salads** is MetroEats' top-line revenue leader with **$10,006** in clean delivered GMV (262 orders), yet it ranks only **#6 in estimated platform commission ($1,336)** because Salads restaurants carry the lowest average commission rate (**13.39%**). Conversely, **Thai** ranks **#3 in GMV ($8,972)** but generates the **#1 platform commission ($1,532)** thanks to a **17.03%** average commission rate, followed by **Ramen ($1,469 at 16.25%)** and **Sushi ($1,431 at 15.24%)**. **Stakeholder action:** Promotion budgets should stop chasing raw GMV alone; featuring Thai, Ramen, and Sushi in app home-screen placements yields higher net platform margin per marketing dollar, while Salads contract renewals should revisit commission tiers.
3. **City Revenue vs. Cancellation Risk:** *Which markets drive top revenue, and where do cancellations spike?*  
   **Austin** is the #1 market (**$16,628** delivered GMV, **10.7%** cancellation rate across 494 orders), while **Denver** records the highest cancellation rate (**15.4%** vs. overall **11.4%** and **Boston 7.7%**). Operations should audit restaurant prep-time SLAs and active driver coverage (`Bike` drivers show the highest cancel rate at **12.8%**) in Denver and Portland (**13.5%**).
4. **Net Revenue by Loyalty Tier & Menu Price Tier:** *Which loyalty tier and menu price tier drive delivered net revenue?*  
   **Silver** customers generate the highest clean delivered net revenue (**$30,468**, **$38.33** gross AOV, **838** delivered orders), outperforming **Gold ($25,782 net, $37.81 gross AOV, 12.3% cancellation)** and **Bronze ($25,502 net, $36.03 AOV)**. **Standard ($10–$20)** and **Premium (>= $20)** menu items drive over 86% of delivered net revenue across every tier, indicating Gold tier perks are not yet increasing Gold order frequency or retention relative to Silver.

---

## 8. Assumptions & Limitations

1. **62 `quantity = 99` Outlier Lines (`$74,916.27` Gross Sales):** Excluding `is_quantity_outlier = TRUE` is required for realistic operational metrics; including those 62 lines almost doubles delivered gross sales from **$86,176.19** to **$161,092.46** (a **46.5%** distortion). Without operations confirming whether these are wholesale catering orders or QA artifacts, dashboards must default to excluding them.
2. **4,883 Item-to-Restaurant Mismatches:** During profiling, `fp_orders` pairs `item_id` values with `restaurant_id` values that do not match the restaurant catalog link in `fp_menu_items`. `fct_order_lines` resolves `dim_restaurant` and `dim_item` independently as flat dimensions rather than snowflaking, so restaurant and item reports work, but dish-level menu attribution per restaurant assumes `fp_orders` is authoritative.
3. **No `updated_at` Timestamp in `fp_customers`:** `snap_customers` tracks Type 2 history via `strategy='check'` on current snapshot runs. Any historical loyalty tier changes that happened before the first snapshot load are not reconstructed.
4. **415 Delivered Orders with Missing Tips (`NULL`) & `order_tip` Repetition:** Blank `discount_amount` and `order_tip` fields are left `NULL` rather than forced to zero, and `order_tip` repeats on multi-item lines of an order. Downstream analysts must filter `is_first_order_line = TRUE` (or `GROUP BY order_id`) when summing tips, and average tips only reflect recorded-tip orders. Adding a companion `fct_orders` order-grain mart would remove this risk for self-service BI users.
5. **Two Unused Duplicate Restaurants & Partial February 2025 Data:** `dim_restaurant` preserves all 42 listings (including 2 zero-order duplicates flagged via `is_duplicate_listing`), so restaurant counts must filter `is_duplicate_listing = FALSE` when counting active partners. Order dates end on February 4, 2025, making February incomplete (`is_partial_month = TRUE`).

---

## 9. Setup & Reproduction Instructions

A new team member can clone and run the full pipeline and dashboard from scratch:

### Prerequisites
- Python 3.10+ (`conda` or `venv`)
- `dbt-core` and `dbt-bigquery` (`>= 1.8`)
- Google Cloud SDK (`gcloud`) with BigQuery access to project `parabolic-eon-481321-m3` (or your own project holding the 5 `fp_*` tables)
- Tableau Desktop (`2025.x` / `2026.x`) to open the `.twbx` workbook

### Step 1: Clone & Install Dependencies
```bash
git clone https://github.com/benjaminzhang2048/aly6600-fp-metroeats-dbt.git
cd aly6600-fp-metroeats-dbt
python -m venv .venv
source .venv/bin/activate
pip install dbt-core dbt-bigquery
```

### Step 2: Configure BigQuery Authentication & dbt Profile
Authenticate via Google Application Default Credentials (no static JSON keys committed to Git):
```bash
gcloud auth application-default login
```

Create `~/.dbt/profiles.yml` (keep credentials out of version control):
```yaml
metroeats_dbt:
  target: dev
  outputs:
    dev:
      type: bigquery
      method: oauth
      project: parabolic-eon-481321-m3
      dataset: m3_metroeats
      location: US
      threads: 4
      timeout_seconds: 300
```

### Step 3: Run & Verify the dbt Pipeline
Because `snap_customers` reads `ref('stg_customers')` and feeds `dim_customer`, use `dbt build` on an empty schema (or run staging before the first snapshot):
```bash
dbt debug
dbt build
```
To run stages individually once `stg_customers` exists:
```bash
dbt snapshot
dbt run
dbt test
dbt docs generate && dbt docs serve --port 8081
```
Expected result: `dbt run` passes **13 models** (`6 tables + 7 views`), `dbt snapshot` passes **1 snapshot**, and `dbt test` passes **51 tests with 0 warnings and 0 errors**.

### Step 4: Explore the Tableau Workbook
Open `milestone4_submission/ALY6600_Milestone4_MetroEats_Dashboard_Yi_Zhang.twbx` in Tableau Desktop. All six star-schema CSV extracts (`fct_order_lines`, `dim_customer`, `dim_restaurant`, `dim_item`, `dim_driver`, `dim_date`) are packaged inside the `.twbx` and joined on their surrogate keys (`customer_key`, `restaurant_key`, `item_key`, `driver_key`, `date_key`).
