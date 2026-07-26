-- name: GetLogCountByHour :many
select
  date_trunc('hour', created_at)::timestamptz as hour,
  count(*) as count
from entries
where created_at >= now() - interval '24 hours'
group by hour
order by hour asc;

-- name: GetTopErrorServices :many
select
  service,
  count(*) as error_count
from entries
where (type = 'log' and level = 'error')
   or (type = 'span' and status = 'error')
group by service
order by error_count desc
limit 5;

-- name: GetDailySummary :one
select
  count(*) filter (where type = 'log') as total_logs,
  count(distinct trace_id) as total_traces,
  count(*) filter (where (type = 'log' and level = 'error') or (type = 'span' and status = 'error')) as total_errors,
  count(*) as total_entries
from entries
where created_at >= date_trunc('day', now());

-- name: GetDistinctServices :many
select distinct service from entries order by service;
