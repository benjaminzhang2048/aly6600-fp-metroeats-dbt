{% snapshot snap_customers %}

{{
    config(
        target_schema='m3_metroeats',
        unique_key='customer_id',
        strategy='check',
        check_cols=['loyalty_tier', 'city', 'state', 'zip_code']
    )
}}

select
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
    signup_date
from {{ ref('stg_customers') }}

{% endsnapshot %}
