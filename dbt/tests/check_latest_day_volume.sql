{{ config(warn_if='>=1', error_if='>=2') }}
with 
latest as (
    select ingest_date, count(*) as n
    from {{ ref('int_topcv__jobs_daily') }}
    where ingest_date = (select max(ingest_date) from {{ ref('int_topcv__jobs_daily') }})
    group by ingest_date
) 

select ingest_date, n, 'duoi_1000' as nguong from latest where n < 1000
union all
select ingest_date, n, 'duoi_200' as nguong from latest where n < 200