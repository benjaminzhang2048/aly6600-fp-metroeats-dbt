{{ config(materialized='table') }}

select
    to_hex(sha256(cast(restaurant_id as string))) as restaurant_key,
    restaurant_id,
    restaurant_name,
    cuisine,
    zip_code,
    city,
    state,
    commission_rate,
    is_active,
    is_duplicate_listing
from {{ ref('stg_restaurants') }}
