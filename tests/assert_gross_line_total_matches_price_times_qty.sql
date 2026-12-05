-- Custom SQL Business Rule Test: Gross Line Total Arithmetic Check
--
-- Why it matters for MetroEats:
-- In fct_order_lines, gross_line_total represents unit_price * quantity before
-- discounts. Source fp_orders includes 62 rows with quantity = 99 and decimal
-- unit prices, so any casting error, zero/negative price, or arithmetic mismatch
-- would distort revenue totals by city and cuisine.
--
-- Downstream impact if broken:
-- Any row failing this check means gross_line_total in fct_order_lines disagrees
-- with unit_price * quantity or contains non-positive prices/quantities, corrupting
-- gross sales and net_line_total across all downstream BI queries.

select
    order_line_key,
    order_id,
    line_no,
    unit_price,
    quantity,
    gross_line_total
from {{ ref('fct_order_lines') }}
where unit_price <= 0
   or quantity <= 0
   or abs(gross_line_total - (unit_price * quantity)) > 0.01
