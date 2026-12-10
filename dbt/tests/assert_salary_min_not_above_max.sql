-- Trả về các dòng lương min lớn hơn max: phải là 0 dòng
select job_day_id, salary_raw, salary_min, salary_max
from {{ ref('int_topcv__jobs_daily') }}
where salary_min > salary_max