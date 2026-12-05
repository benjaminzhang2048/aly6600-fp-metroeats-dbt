{{ config(materialized='table') }}

select
    to_hex(sha256(cast(item_id as string))) as item_key,
    item_id,
    item_name,
    item_category,
    base_price,
    case
        when base_price < 10 then 'Budget'
        when base_price <= 18 then 'Standard'
        else 'Premium'
    end as price_tier,
    catalog_restaurant_id
from {{ ref('stg_menu_items') }}
