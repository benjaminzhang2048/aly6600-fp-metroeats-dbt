-- Custom SQL Business Rule Test: Order-Level Tip & First-Line Integrity
--
-- Why it matters for MetroEats:
-- As documented in Milestone 1 (Prediction: Mixed grain will complicate the
-- dimensional model) and Milestone 2 (Evolution Note 1), order_tip is recorded
-- once per order in the business process but repeats on every line of fp_orders.
-- Downstream order-level tip queries rely on is_first_order_line = TRUE (or
-- grouping by order_id) so tips are never summed multiple times across lines.
--
-- Downstream impact if broken:
-- If an order had zero or multiple is_first_order_line flags, or inconsistent
-- tip values across its lines, filtering WHERE is_first_order_line would either
-- drop or double-count recorded tips in fct_order_lines.

with per_order as (

    select
        order_id,
        countif(is_first_order_line) as first_line_flags,
        count(distinct order_tip) as distinct_nonnull_tips,
        countif(order_tip is null) as null_tip_lines,
        count(*) as total_lines
    from {{ ref('fct_order_lines') }}
    group by order_id

)

select
    order_id,
    first_line_flags,
    distinct_nonnull_tips,
    null_tip_lines,
    total_lines
from per_order
where first_line_flags != 1
   or distinct_nonnull_tips > 1
   or (null_tip_lines > 0 and null_tip_lines < total_lines)
