{{ config(materialized='table') }}

SELECT COUNT(*) AS event_count
FROM {{ source('ga4', 'events') }}
WHERE _TABLE_SUFFIX = '20201201'