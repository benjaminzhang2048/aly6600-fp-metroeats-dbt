with source_menu_items as (

    select *
    from {{ source('metroeats_raw', 'fp_menu_items') }}

),

cleaned as (

    select
        cast(item_id as int64) as item_id,
        cast(restaurant_id as int64) as catalog_restaurant_id,
        trim(cast(item_name as string)) as item_name,
        initcap(trim(cast(item_category as string))) as item_category,
        cast(base_price as numeric) as base_price
    from source_menu_items

)

select * from cleaned
