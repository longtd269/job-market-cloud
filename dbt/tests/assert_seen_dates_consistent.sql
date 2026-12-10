-- first_seen <= last_seen và days_seen không vượt quá số ngày giữa hai mốc
select job_url, first_seen_date, last_seen_date, days_seen
from {{ ref('int_topcv__jobs_deduped') }}
where first_seen_date > last_seen_date
   or days_seen > date_diff(last_seen_date, first_seen_date, day) + 1