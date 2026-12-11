with jobs as (

    select * from {{ ref('int_topcv__jobs_deduped') }}

),

latest as (

    -- ngày mới nhất có dữ liệu: tin còn thấy ở ngày này là tin đang mở
    select max(last_seen_date) as latest_date from jobs

),

converted as (

    select
        jobs.*,
        case salary_unit
            when 'VND_TRIEU' then 1.0
            when 'USD' then {{ var('usd_to_vnd_trieu') }}
        end as to_trieu
    from jobs

),

salaried as (

    select
        *,
        round(salary_min * to_trieu, 1) as salary_min_trieu,
        round(salary_max * to_trieu, 1) as salary_max_trieu,
        -- quy ước: có cả hai đầu thì lấy trung bình, có một đầu thì lấy đầu đó
        round(
            case
                when salary_min is not null and salary_max is not null then (salary_min + salary_max) / 2
                else coalesce(salary_min, salary_max)
            end * to_trieu,
            1
        ) as salary_mid_trieu
    from converted

)

select
    s.job_url,
    to_hex(md5(lower(trim(s.company_name)))) as company_key,
    s.job_title,
    s.company_name,
    s.city_primary,
    array_length(s.cities) as n_cities,
    s.job_level,
    s.first_seen_date,
    s.last_seen_date,
    s.days_seen,
    s.last_seen_date = l.latest_date as is_active,
    s.salary_parse_status,
    s.salary_unit as salary_unit_original,
    s.salary_min_trieu,
    s.salary_max_trieu,
    s.salary_mid_trieu,
    case
        when s.salary_mid_trieu is null then 'Không công bố'
        when s.salary_mid_trieu < 10 then '< 10 triệu'
        when s.salary_mid_trieu < 20 then '10–20 triệu'
        when s.salary_mid_trieu < 30 then '20–30 triệu'
        when s.salary_mid_trieu < 50 then '30–50 triệu'
        else '50+ triệu'
    end as salary_band
from salaried as s
cross join latest as l

