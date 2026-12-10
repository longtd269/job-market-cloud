{{ config(severity='warn') }}
-- Cảnh báo khi hơn 5% tin có chuỗi lương mà SQL không hiểu: dấu hiệu TopCV đổi định dạng
select
    countif(salary_parse_status = 'unparsed') as n_unparsed,
    count(*) as n_total
from {{ ref('int_topcv__jobs_daily') }}
having countif(salary_parse_status = 'unparsed') > 0.05 * count(*)