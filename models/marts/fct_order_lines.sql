{{ config(materialized='table') }}

-- Initial load links historical order lines to the current Type 2 customer version.
-- Once incremental snapshot history accumulates, point-in-time joins should match
-- order_datetime against effective_date and expiration_date.
with lines as (

    select *
    from {{ ref('int_order_lines_reconciled') }}

),

customers as (

    select
        customer_key,
        customer_id
    from {{ ref('dim_customer') }}
    where is_current

),

restaurants as (

    select
        restaurant_key,
        restaurant_id
    from {{ ref('dim_restaurant') }}

),

items as (

    select
        item_key,
        item_id
    from {{ ref('dim_item') }}

),

drivers as (

    select
        driver_key,
        driver_id
    from {{ ref('dim_driver') }}

),

dates as (

    select
        date_key
    from {{ ref('dim_date') }}

)

select
    l.order_line_key,
    l.order_id,
    l.line_no,
    l.order_status,
    l.payment_method,
    c.customer_key,
    r.restaurant_key,
    i.item_key,
    d.driver_key,
    dt.date_key,
    l.order_datetime,
    l.quantity,
    l.unit_price,
    l.gross_line_total,
    l.discount_amount,
    l.net_line_total,
    l.order_tip,
    l.is_first_order_line,
    l.is_quantity_outlier,
    l.has_raw_city_conflict
from lines as l
left join customers as c
    on l.customer_id = c.customer_id
left join restaurants as r
    on l.restaurant_id = r.restaurant_id
left join items as i
    on l.item_id = i.item_id
left join drivers as d
    on l.driver_id = d.driver_id
left join dates as dt
    on l.date_key = dt.date_key
