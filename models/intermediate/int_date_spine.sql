with date_bounds as (

    select
        min(date(order_datetime)) as min_order_date,
        max(date(order_datetime)) as max_order_date
    from {{ ref('stg_orders') }}

),

spine as (

    select
        calendar_date as full_date,
        date_bounds.max_order_date
    from date_bounds,
    unnest(generate_date_array(date_bounds.min_order_date, date_bounds.max_order_date)) as calendar_date

)

select
    cast(format_date('%Y%m%d', full_date) as int64) as date_key,
    full_date,
    extract(year from full_date) as year_num,
    extract(quarter from full_date) as quarter_num,
    extract(month from full_date) as month_num,
    format_date('%Y-%m', full_date) as year_month,
    format_date('%B', full_date) as month_name,
    format_date('%A', full_date) as day_of_week,
    extract(dayofweek from full_date) in (1, 7) as is_weekend,
    last_day(full_date) > max_order_date as is_partial_month
from spine
