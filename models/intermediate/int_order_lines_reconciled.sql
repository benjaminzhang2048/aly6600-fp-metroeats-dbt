with orders as (

    select *
    from {{ ref('stg_orders') }}

),

customers as (

    select
        customer_id,
        city as master_city,
        state as master_state,
        zip_code as master_zip_code
    from {{ ref('stg_customers') }}

),

reconciled as (

    select
        to_hex(sha256(concat(cast(o.order_id as string), '|', cast(o.line_no as string)))) as order_line_key,
        o.order_id,
        o.line_no,
        o.order_datetime,
        cast(format_date('%Y%m%d', date(o.order_datetime)) as int64) as date_key,
        o.customer_id,
        o.restaurant_id,
        o.driver_id,
        o.item_id,
        o.order_status,
        o.payment_method,
        o.quantity,
        o.unit_price,
        o.gross_line_total,
        o.discount_amount,
        o.gross_line_total - coalesce(o.discount_amount, 0) as net_line_total,
        o.order_tip,
        o.line_no = 1 as is_first_order_line,
        o.is_quantity_outlier,
        o.raw_customer_city != c.master_city as has_raw_city_conflict
    from orders as o
    left join customers as c
        on o.customer_id = c.customer_id

)

select * from reconciled
