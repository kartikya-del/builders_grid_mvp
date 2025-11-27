-- sql/functions.sql
-- RPC: logs_per_day(days int) -> returns last N days counts

CREATE OR REPLACE FUNCTION logs_per_day(days integer)
RETURNS TABLE(day text, count integer) AS $$
BEGIN
  RETURN QUERY
  SELECT to_char((date AT TIME ZONE 'UTC')::date, 'YYYY-MM-DD') as day, count(*)
  FROM logs
  WHERE date >= (now()::date - (days - 1))
  GROUP BY (date::date)
  ORDER BY day;
END;
$$ LANGUAGE plpgsql;
