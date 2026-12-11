-- Reconciliation: fct phải có đúng bằng số tin của deduped, không thừa không thiếu
select n_fct, n_deduped
from (
    select
        (select count(*) from {{ ref('fct_job_postings') }})       as n_fct,
        (select count(*) from {{ ref('int_topcv__jobs_deduped') }}) as n_deduped
)
where n_fct != n_deduped