with 
daily as (

    select ingest_date, job_url, city_primary
    from {{ ref('int_topcv__jobs_daily') }}

),

first_seen as (

    select job_url, min(ingest_date) as first_seen_date
    from daily
    group by job_url

)

select
    d.ingest_date,
    d.city_primary,
    count(*)                                  as n_open_jobs,
    countif(d.ingest_date = f.first_seen_date) as n_new_jobs
from daily as d
inner join first_seen as f using (job_url)
group by d.ingest_date, d.city_primary