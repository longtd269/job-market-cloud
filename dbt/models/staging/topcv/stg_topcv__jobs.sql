WITH source AS (
    SELECT *
    FROM {{ source('topcv', 'jobs') }}
    WHERE ingest_date >= '{{ var("raw_start_date") }}'
),

renamed AS (
    SELECT
        to_hex(md5(concat(job_url, '|', cast(ingest_date as string)))) as job_day_id,
        ingest_date,
        job_url,
        trim(job_title)                            as job_title,
        nullif(trim(company), '')                  as company_name,
        salary                                     as salary_raw,
        split(address, ': ')                       as cities,
        trim(split(address, ': ')[safe_offset(0)]) as city_primary,
        `time`                                     as updated_label_raw,
        _source_file                               as source_file,
        _ingested_at                               as ingested_at
    FROM source
)

SELECT * FROM renamed