-- Grain của agg_jobs_daily_city: mỗi (ngày, thành phố) chỉ một dòng
select ingest_date, city_primary, count(*) as n
from {{ ref('agg_jobs_daily_city') }}
group by ingest_date, city_primary
having count(*) > 1