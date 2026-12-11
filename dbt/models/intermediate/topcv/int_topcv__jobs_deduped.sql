{{ config(materialized='table') }}
with 
daily as (

    select * from {{ ref('int_topcv__jobs_daily') }}

),

ranked as (

    select
        *,
        min(ingest_date) over (partition by job_url) as first_seen_date,
        max(ingest_date) over (partition by job_url) as last_seen_date,
        count(*)         over (partition by job_url) as days_seen
    from daily
    where true  -- giữ QUALIFY tương thích mọi phiên bản BigQuery
    qualify row_number() over (
        partition by job_url
        order by ingest_date desc, ingested_at desc
    ) = 1

)

select
    job_url,
    first_seen_date,
    last_seen_date,
    days_seen,
    job_title,
    job_level,
    company_name,
    city_primary,
    cities,
    salary_raw,
    salary_min,
    salary_max,
    salary_unit,
    salary_parse_status
from ranked
