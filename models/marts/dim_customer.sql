{{ config(materialized='table') }}

select
    dbt_scd_id as customer_key,
    customer_id,
    first_name,
    last_name,
    full_name,
    email,
    phone,
    zip_code,
    city,
    state,
    loyalty_tier,
    signup_date,
    date(dbt_valid_from) as effective_date,
    coalesce(date(dbt_valid_to), date '9999-12-31') as expiration_date,
    dbt_valid_to is null as is_current
from {{ ref('snap_customers') }}
