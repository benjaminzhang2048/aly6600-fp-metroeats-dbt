with source_orders as (

    select *
    from {{ source('metroeats_raw', 'fp_orders') }}

),

cleaned as (

    select
        cast(order_id as int64) as order_id,
        row_number() over (
            partition by cast(order_id as int64)
            order by
                cast(item_id as int64),
                cast(unit_price as numeric),
                cast(quantity as int64),
                cast(discount as numeric),
                cast(tip as numeric)
        ) as line_no,
        cast(order_datetime as timestamp) as order_datetime,
        cast(customer_id as int64) as customer_id,
        trim(cast(customer_city as string)) as raw_customer_city,
        lpad(cast(customer_zip as string), 5, '0') as raw_customer_zip,
        upper(trim(cast(customer_state as string))) as raw_customer_state,
        cast(restaurant_id as int64) as restaurant_id,
        cast(driver_id as int64) as driver_id,
        cast(item_id as int64) as item_id,
        initcap(trim(cast(item_category as string))) as raw_item_category,
        cast(unit_price as numeric) as unit_price,
        cast(quantity as int64) as quantity,
        cast(quantity as int64) = 99 as is_quantity_outlier,
        cast(line_total as numeric) as gross_line_total,
        cast(discount as numeric) as discount_amount,
        cast(tip as numeric) as order_tip,
        lower(trim(cast(payment_method as string))) as payment_method,
        lower(trim(cast(order_status as string))) as order_status
    from source_orders

)

select * from cleaned
