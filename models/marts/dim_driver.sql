{{ config(materialized='table') }}

select
    to_hex(sha256(cast(driver_id as string))) as driver_key,
    driver_id,
    driver_name,
    vehicle_type,
    region,
    hire_date,
    driver_status
from {{ ref('stg_drivers') }}
