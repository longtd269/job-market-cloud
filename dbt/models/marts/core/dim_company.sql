with
jobs as (
    select * from {{ ref('int_topcv__jobs_deduped')}}
    where company_name is not null
)

select
    to_hex(md5(lower(trim(company_name)))) as company_key,
    max(company_name)                      as company_name,
    count(*)                               as n_jobs_total,
    min(first_seen_date)                   as first_seen_date,
    max(last_seen_date)                    as last_seen_date
from jobs
group by company_key