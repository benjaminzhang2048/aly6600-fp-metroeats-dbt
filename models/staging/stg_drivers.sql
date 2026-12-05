with source_drivers as (

    select *
    from {{ source('metroeats_raw', 'fp_drivers') }}

),

cleaned as (

    select
        cast(driver_id as int64) as driver_id,
        trim(cast(driver_name as string)) as driver_name,
        trim(cast(vehicle_type as string)) as vehicle_type,
        trim(cast(region as string)) as region,
        cast(hire_date as date) as hire_date,
        trim(cast(status as string)) as driver_status
    from source_drivers

)

select * from cleaned
