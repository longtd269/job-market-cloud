{{
    config(
        materialized='incremental',
        incremental_strategy='insert_overwrite',
        partition_by={'field': 'ingest_date', 'data_type': 'date', 'granularity': 'day'},
        on_schema_change='fail'
    )
}}

with staged as (

    select *
    from {{ ref('stg_topcv__jobs') }}
    {% if is_incremental() %}
    -- chạy thường ngày: chỉ xử lý lại vài ngày gần nhất
    where ingest_date >= date_sub(current_date(), interval {{ var('lookback_days') }} day)
    {% endif %}

),

normalized as (

    select
        *,
        lower(trim(regexp_replace(normalize(salary_raw, NFC), r'\s+', ' '))) as salary_text
    from staged

),

tokenized as (

    select
        *,
        regexp_extract(salary_text, r'(triệu|usd)$') as salary_unit,
        array(
            select safe_cast(replace(n, ',', '') as float64)
            from unnest(regexp_extract_all(salary_text, r'\d[\d,.]*')) as n with offset as pos
            order by pos
        ) as salary_numbers
    from normalized

),

parsed as (

    select
        *,
        case
            when salary_unit is null then null
            when array_length(salary_numbers) = 2 and strpos(salary_text, '-') > 0
                then salary_numbers[offset(0)]
            when array_length(salary_numbers) = 1 and regexp_contains(salary_text, r'^(trên|từ|from)')
                then salary_numbers[offset(0)]
        end as salary_min,
        case
            when salary_unit is null then null
            when array_length(salary_numbers) = 2 and strpos(salary_text, '-') > 0
                then salary_numbers[offset(1)]
            when array_length(salary_numbers) = 1 and regexp_contains(salary_text, r'^(tới|đến|up to|dưới)')
                then salary_numbers[offset(0)]
        end as salary_max
    from tokenized

)

select
    job_day_id,
    ingest_date,
    job_url,
    job_title,
    case
        when regexp_contains(lower(job_title), r'intern|thực tập') then 'intern'
        when regexp_contains(lower(job_title), r'fresher|junior') then 'junior'
        when regexp_contains(lower(job_title), r'lead|trưởng|manager|quản lý|head') then 'lead_manager'
        when regexp_contains(lower(job_title), r'senior|\bsr\b') then 'senior'
        else 'unspecified'
    end as job_level,
    company_name,
    city_primary,
    cities,
    salary_raw,
    salary_min,
    salary_max,
    case
        when salary_min is null and salary_max is null then null
        when salary_unit = 'triệu' then 'VND_TRIEU'
        when salary_unit = 'usd' then 'USD'
    end as salary_unit,
    case
        when salary_text = 'không lương' then 'unpaid'
        when salary_text in ('thoả thuận', 'thỏa thuận') then 'negotiable'
        when salary_min is not null or salary_max is not null then 'parsed'
        else 'unparsed'
    end as salary_parse_status,
    updated_label_raw,
    ingested_at
from parsed