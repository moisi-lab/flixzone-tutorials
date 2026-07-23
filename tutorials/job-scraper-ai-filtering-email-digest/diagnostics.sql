-- How many jobs per source, last 7 days?
SELECT source, COUNT(*) as total,
       SUM(CASE WHEN ai_score >= 7 THEN 1 ELSE 0 END) as high_match
FROM jobs
WHERE scraped_at >= datetime('now', '-7 days')
GROUP BY source;

-- Scrape run history
SELECT source, started_at, jobs_found, jobs_new, duration_secs, error
FROM scrape_runs
ORDER BY started_at DESC
LIMIT 20;

-- Email send history
SELECT sent_at, recipient, jobs_included, status
FROM email_sends
ORDER BY sent_at DESC
LIMIT 10;

-- Average AI score by source (are some boards consistently better?)
SELECT source, ROUND(AVG(ai_score), 1) as avg_score, COUNT(*) as total
FROM jobs
WHERE ai_score IS NOT NULL
GROUP BY source
ORDER BY avg_score DESC;

-- Jobs scored 8+ that you haven't seen yet
SELECT title, company, ai_score, ai_reasoning, url
FROM jobs
WHERE ai_score >= 8 AND emailed = 0
ORDER BY ai_score DESC;

-- Find jobs where the AI score seems wrong
-- (you applied but AI scored low, or AI scored high but job was irrelevant)
SELECT title, company, ai_score, ai_reasoning
FROM jobs
WHERE ai_score IS NOT NULL
ORDER BY scraped_at DESC
LIMIT 50;

-- Age-adjusted score (loses 0.5 points per day after day 3)
SELECT title, company, ai_score,
       MAX(0, ai_score - GREATEST(0, (julianday('now') - julianday(scraped_at) - 3) * 0.5))
       AS adjusted_score
FROM jobs
WHERE emailed = 0 AND ai_score >= 3
ORDER BY adjusted_score DESC;
