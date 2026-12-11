-- Lương đại diện phải nằm giữa min và max khi có đủ hai đầu
select job_url, salary_min_trieu, salary_mid_trieu, salary_max_trieu
from {{ ref('fct_job_postings') }}
where salary_min_trieu is not null
  and salary_max_trieu is not null
  and salary_mid_trieu not between salary_min_trieu and salary_max_trieu