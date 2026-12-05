{{ config(materialized='table') }}

select
    date_key,
    full_date,
    year_num,
    quarter_num,
    month_num,
    year_month,
    month_name,
    day_of_week,
    is_weekend,
    is_partial_month
from {{ ref('int_date_spine') }}
