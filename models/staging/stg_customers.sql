with source_customers as (

    select *
    from {{ source('metroeats_raw', 'fp_customers') }}

),

cleaned as (

    select
        cast(customer_id as int64) as customer_id,
        trim(cast(first_name as string)) as first_name,
        trim(cast(last_name as string)) as last_name,
        concat(trim(cast(first_name as string)), ' ', trim(cast(last_name as string))) as full_name,
        nullif(lower(trim(cast(email as string))), '') as email,
        nullif(trim(cast(phone as string)), '') as phone,
        lpad(cast(zip as string), 5, '0') as zip_code,
        trim(cast(city as string)) as city,
        upper(trim(cast(state as string))) as state,
        trim(cast(loyalty_tier as string)) as loyalty_tier,
        cast(signup_date as date) as signup_date
    from source_customers

)

select * from cleaned
