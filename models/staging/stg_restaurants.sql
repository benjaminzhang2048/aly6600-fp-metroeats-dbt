with source_restaurants as (

    select *
    from {{ source('metroeats_raw', 'fp_restaurants') }}

),

cleaned as (

    select
        cast(restaurant_id as int64) as restaurant_id,
        trim(cast(restaurant_name as string)) as restaurant_name,
        initcap(trim(cast(cuisine as string))) as cuisine,
        lpad(cast(zip as string), 5, '0') as zip_code,
        trim(cast(city as string)) as city,
        upper(trim(cast(state as string))) as state,
        cast(commission_rate as numeric) as commission_rate,
        cast(is_active as int64) = 1 as is_active,
        row_number() over (
            partition by lower(trim(cast(restaurant_name as string)))
            order by cast(restaurant_id as int64)
        ) > 1 as is_duplicate_listing
    from source_restaurants

)

select * from cleaned
