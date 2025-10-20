-- ============================================
-- Jumper Media Analytics Queries
-- Performance-optimized for large-scale data
-- Created by Carlos Borraz 2025-10-19
-- ============================================

-- ============================================
-- QUERY 1: Top Authors by Engagement (Last 30 Days)
-- Carlos Note: Focused on recent performance with engagement rate
-- ============================================
-- Performance optimizations (My Suggestions):
-- - Uses materialized view for pre-aggregated data
-- - Date filter allows index usage on publish_date
-- - Limits result set early

WITH author_metrics AS (
    SELECT 
        es.author_id,
        es.author_name,
        es.category,
        COUNT(DISTINCT es.post_id) as post_count,
        SUM(es.view_count) as total_views,
        SUM(es.like_count) as total_likes,
        SUM(es.comment_count) as total_comments,
        SUM(es.share_count) as total_shares,
        SUM(es.total_engagements) as total_engagements,
        AVG(es.total_engagements) as avg_engagements_per_post,
        -- Engagement rate: (likes + comments + shares) / views
        CASE 
            WHEN SUM(es.view_count) > 0 
            THEN ROUND((SUM(es.like_count) + SUM(es.comment_count) + SUM(es.share_count))::NUMERIC 
                      / SUM(es.view_count) * 100, 2)
            ELSE 0 
        END as engagement_rate_pct
    FROM engagement_summary es
    WHERE es.publish_date >= CURRENT_DATE - INTERVAL '30 days'
    GROUP BY es.author_id, es.author_name, es.category
)
SELECT 
    author_name,
    category,
    post_count,
    total_views,
    total_likes,
    total_comments,
    total_shares,
    total_engagements,
    ROUND(avg_engagements_per_post, 2) as avg_engagements_per_post,
    engagement_rate_pct,
    -- Composite score: weighted engagement metric
    ROUND((total_views * 0.1 + total_likes * 1 + total_comments * 2 + total_shares * 3)::NUMERIC, 2) as engagement_score
FROM author_metrics
ORDER BY total_engagements DESC
LIMIT 20;


-- ============================================
-- QUERY 2: Top Categories by Engagement (Last 90 Days)
-- Carlos Note: Identifies high-performing content areas
-- ============================================
WITH category_metrics AS (
    SELECT 
        es.category,
        COUNT(DISTINCT es.post_id) as post_count,
        COUNT(DISTINCT es.author_id) as author_count,
        SUM(es.view_count) as total_views,
        SUM(es.like_count) as total_likes,
        SUM(es.comment_count) as total_comments,
        SUM(es.share_count) as total_shares,
        SUM(es.total_engagements) as total_engagements,
        AVG(es.total_engagements) as avg_engagements_per_post,
        -- Viral content percentage (top 10% engagement)
        ROUND(
            COUNT(*) FILTER (
                WHERE es.total_engagements >= PERCENTILE_CONT(0.9) 
                WITHIN GROUP (ORDER BY es.total_engagements) OVER ()
            )::NUMERIC / COUNT(*)::NUMERIC * 100, 
            2
        ) as viral_content_pct
    FROM engagement_summary es
    WHERE es.publish_date >= CURRENT_DATE - INTERVAL '90 days'
    GROUP BY es.category
)
SELECT 
    category,
    post_count,
    author_count,
    total_views,
    total_likes,
    total_comments,
    total_shares,
    total_engagements,
    ROUND(avg_engagements_per_post, 2) as avg_engagements_per_post,
    viral_content_pct,
    ROUND(total_engagements::NUMERIC / post_count, 2) as engagement_per_post
FROM category_metrics
ORDER BY total_engagements DESC;


-- ============================================
-- QUERY 3: Time-of-Day Engagement Patterns
-- Carlos Note: Identifies optimal posting times by analyzing engagement patterns
-- ============================================
-- Identifies optimal posting times by analyzing engagement patterns
-- Uses CTEs for clarity and maintainability

WITH hourly_engagement AS (
    SELECT 
        es.publish_hour,
        COUNT(DISTINCT es.post_id) as posts_published,
        SUM(es.view_count) as total_views,
        SUM(es.like_count) as total_likes,
        SUM(es.comment_count) as total_comments,
        SUM(es.share_count) as total_shares,
        AVG(es.total_engagements) as avg_engagements,
        -- Calculate engagement velocity (engagements per hour after publish)
        AVG(
            CASE 
                WHEN es.total_engagements > 0 
                THEN es.total_engagements / GREATEST(
                    EXTRACT(EPOCH FROM (NOW() - es.publish_timestamp)) / 3600, 
                    1
                )
                ELSE 0 
            END
        ) as engagement_velocity
    FROM engagement_summary es
    WHERE es.publish_date >= CURRENT_DATE - INTERVAL '60 days'
    GROUP BY es.publish_hour
)
SELECT 
    publish_hour,
    CASE 
        WHEN publish_hour BETWEEN 0 AND 5 THEN 'Late Night'
        WHEN publish_hour BETWEEN 6 AND 11 THEN 'Morning'
        WHEN publish_hour BETWEEN 12 AND 17 THEN 'Afternoon'
        WHEN publish_hour BETWEEN 18 AND 21 THEN 'Evening'
        ELSE 'Night'
    END as time_period,
    posts_published,
    total_views,
    total_likes,
    total_comments,
    total_shares,
    ROUND(avg_engagements, 2) as avg_engagements,
    ROUND(engagement_velocity, 2) as engagement_velocity,
    -- Rank hours by performance
    RANK() OVER (ORDER BY avg_engagements DESC) as engagement_rank
FROM hourly_engagement
ORDER BY publish_hour;


-- ============================================
-- QUERY 4: Day-of-Week Engagement Patterns
-- Carlos Note: Analyzes engagement trends by day of the week
-- ============================================
WITH daily_engagement AS (
    SELECT 
        es.publish_dow,
        CASE es.publish_dow
            WHEN 0 THEN 'Sunday'
            WHEN 1 THEN 'Monday'
            WHEN 2 THEN 'Tuesday'
            WHEN 3 THEN 'Wednesday'
            WHEN 4 THEN 'Thursday'
            WHEN 5 THEN 'Friday'
            WHEN 6 THEN 'Saturday'
        END as day_name,
        COUNT(DISTINCT es.post_id) as posts_published,
        AVG(es.view_count) as avg_views,
        AVG(es.like_count) as avg_likes,
        AVG(es.comment_count) as avg_comments,
        AVG(es.share_count) as avg_shares,
        AVG(es.total_engagements) as avg_total_engagements,
        -- Engagement consistency (lower std dev = more predictable)
        STDDEV(es.total_engagements) as engagement_stddev
    FROM engagement_summary es
    WHERE es.publish_date >= CURRENT_DATE - INTERVAL '60 days'
    GROUP BY es.publish_dow
)
SELECT 
    day_name,
    posts_published,
    ROUND(avg_views, 2) as avg_views,
    ROUND(avg_likes, 2) as avg_likes,
    ROUND(avg_comments, 2) as avg_comments,
    ROUND(avg_shares, 2) as avg_shares,
    ROUND(avg_total_engagements, 2) as avg_total_engagements,
    ROUND(engagement_stddev, 2) as engagement_stddev,
    -- Calculate consistency score (higher is more consistent)
    CASE 
        WHEN engagement_stddev > 0 
        THEN ROUND(avg_total_engagements / engagement_stddev, 2)
        ELSE 0 
    END as consistency_score
FROM daily_engagement
ORDER BY publish_dow;


-- ============================================
-- QUERY 5: Underperforming Authors/Categories
-- High volume, low engagement (opportunity areas)
-- Carlos Note: Identifies authors and categories with high content volume but low engagement
-- ============================================
WITH author_performance AS (
    SELECT 
        es.author_id,
        es.author_name,
        es.category,
        COUNT(DISTINCT es.post_id) as post_count,
        AVG(es.total_engagements) as avg_engagements,
        AVG(es.view_count) as avg_views,
        -- Calculate engagement rate
        AVG(
            CASE 
                WHEN es.view_count > 0 
                THEN (es.like_count + es.comment_count + es.share_count)::NUMERIC / es.view_count
                ELSE 0 
            END
        ) * 100 as avg_engagement_rate_pct,
        -- Percentile ranking
        PERCENT_RANK() OVER (ORDER BY AVG(es.total_engagements)) as engagement_percentile,
        PERCENT_RANK() OVER (ORDER BY COUNT(DISTINCT es.post_id)) as volume_percentile
    FROM engagement_summary es
    WHERE es.publish_date >= CURRENT_DATE - INTERVAL '90 days'
    GROUP BY es.author_id, es.author_name, es.category
    HAVING COUNT(DISTINCT es.post_id) >= 5  -- Minimum volume threshold
)
SELECT 
    author_name,
    category,
    post_count,
    ROUND(avg_engagements, 2) as avg_engagements,
    ROUND(avg_views, 2) as avg_views,
    ROUND(avg_engagement_rate_pct, 2) as avg_engagement_rate_pct,
    ROUND(engagement_percentile * 100, 1) as engagement_percentile,
    ROUND(volume_percentile * 100, 1) as volume_percentile
    -- Opportunity score: high volume, low engagement
    ROUND((volume_percentile - engagement_percentile) * 100, 1) as opportunity_score
FROM author_performance
WHERE volume_percentile > 0.5  -- High volume authors
  AND engagement_percentile < 0.5  -- Low engagement
ORDER BY opportunity_score DESC
LIMIT 20;


-- ============================================
-- QUERY 6: Content Performance by Characteristics
-- Analyze impact of media, promotion, content length
-- Carlos Note: Evaluates how different content features affect engagement metrics
-- ============================================
WITH content_analysis AS (
    SELECT 
        es.has_media,
        pm.is_promoted,
        CASE 
            WHEN es.content_length < 500 THEN 'Short (<500)'
            WHEN es.content_length BETWEEN 500 AND 1000 THEN 'Medium (500-1000)'
            WHEN es.content_length BETWEEN 1000 AND 1500 THEN 'Long (1000-1500)'
            ELSE 'Very Long (>1500)'
        END as content_length_bucket,
        COUNT(*) as post_count,
        AVG(es.view_count) as avg_views,
        AVG(es.like_count) as avg_likes,
        AVG(es.comment_count) as avg_comments,
        AVG(es.share_count) as avg_shares,
        AVG(es.total_engagements) as avg_engagements,
        -- Conversion funnel metrics
        AVG(CASE WHEN es.view_count > 0 THEN es.like_count::NUMERIC / es.view_count ELSE 0 END) as view_to_like_rate,
        AVG(CASE WHEN es.like_count > 0 THEN es.comment_count::NUMERIC / es.like_count ELSE 0 END) as like_to_comment_rate,
        AVG(CASE WHEN es.comment_count > 0 THEN es.share_count::NUMERIC / es.comment_count ELSE 0 END) as comment_to_share_rate
    FROM engagement_summary es
    JOIN post_metadata pm ON es.post_id = pm.post_id
    WHERE es.publish_date >= CURRENT_DATE - INTERVAL '60 days'
    GROUP BY es.has_media, pm.is_promoted, content_length_bucket
)
SELECT 
    has_media,
    is_promoted,
    content_length_bucket,
    post_count,
    ROUND(avg_views, 2) as avg_views,
    ROUND(avg_likes, 2) as avg_likes,
    ROUND(avg_comments, 2) as avg_comments,
    ROUND(avg_shares, 2) as avg_shares,
    ROUND(avg_engagements, 2) as avg_engagements,
    ROUND(view_to_like_rate * 100, 2) as view_to_like_pct,
    ROUND(like_to_comment_rate * 100, 2) as like_to_comment_pct,
    ROUND(comment_to_share_rate * 100, 2) as comment_to_share_pct
FROM content_analysis
ORDER BY has_media DESC, is_promoted DESC, avg_engagements DESC;


-- ============================================
-- QUERY 7: Engagement Cohort Analysis
-- User behavior by signup cohort and segment
-- Carlos Note: Analyzes engagement patterns based on user signup cohorts and segments
-- ============================================
WITH user_engagement AS (
    SELECT 
        u.user_segment,
        DATE_TRUNC('month', u.signup_date) as signup_month,
        COUNT(DISTINCT u.user_id) as user_count,
        COUNT(DISTINCT e.engagement_id) as total_engagements,
        COUNT(DISTINCT e.post_id) as unique_posts_engaged,
        COUNT(DISTINCT CASE WHEN e.type = 'view' THEN e.engagement_id END) as views,
        COUNT(DISTINCT CASE WHEN e.type = 'like' THEN e.engagement_id END) as likes,
        COUNT(DISTINCT CASE WHEN e.type = 'comment' THEN e.engagement_id END) as comments,
        COUNT(DISTINCT CASE WHEN e.type = 'share' THEN e.engagement_id END) as shares,
        -- Calculate days since signup for activity rate
        AVG(CURRENT_DATE - u.signup_date) as avg_days_since_signup
    FROM users u
    LEFT JOIN engagements e ON u.user_id = e.user_id
    WHERE u.signup_date >= CURRENT_DATE - INTERVAL '12 months'
    GROUP BY u.user_segment, DATE_TRUNC('month', u.signup_date)
)
SELECT 
    user_segment,
    TO_CHAR(signup_month, 'YYYY-MM') as signup_month,
    user_count,
    total_engagements,
    unique_posts_engaged,
    views,
    likes,
    comments,
    shares,
    ROUND(total_engagements::NUMERIC / NULLIF(user_count, 0), 2) as engagements_per_user,
    ROUND(unique_posts_engaged::NUMERIC / NULLIF(user_count, 0), 2) as posts_per_user,
    -- Activity rate: engagements per user per day since signup
    ROUND(
        total_engagements::NUMERIC / 
        NULLIF(user_count * avg_days_since_signup, 0), 
        4
    ) as daily_engagement_rate
FROM user_engagement
ORDER BY signup_month DESC, user_segment;


-- ============================================
-- QUERY 8: Trending Posts (Last 7 Days)
-- Identify posts with accelerating engagement
-- Carlos Note: Highlights posts gaining traction rapidly
-- ============================================
WITH recent_posts AS (
    SELECT 
        p.post_id,
        p.title,
        p.author_id,
        a.name as author_name,
        p.category,
        p.publish_timestamp,
        EXTRACT(EPOCH FROM (NOW() - p.publish_timestamp)) / 3600 as hours_since_publish
    FROM posts p
    JOIN authors a ON p.author_id = a.author_id
    WHERE p.publish_timestamp >= CURRENT_TIMESTAMP - INTERVAL '7 days'
),
engagement_velocity AS (
    SELECT 
        rp.post_id,
        rp.title,
        rp.author_name,
        rp.category,
        rp.publish_timestamp,
        COUNT(e.engagement_id) as total_engagements,
        -- Calculate velocity: engagements per hour
        CASE 
            WHEN rp.hours_since_publish > 0 
            THEN COUNT(e.engagement_id)::NUMERIC / rp.hours_since_publish
            ELSE 0 
        END as engagement_velocity,
        -- Recent velocity (last 24 hours)
        COUNT(e.engagement_id) FILTER (
            WHERE e.engaged_timestamp >= CURRENT_TIMESTAMP - INTERVAL '24 hours'
        ) as last_24h_engagements,
        -- Acceleration: comparing recent vs overall velocity
        CASE 
            WHEN rp.hours_since_publish > 24 
            THEN (
                COUNT(e.engagement_id) FILTER (
                    WHERE e.engaged_timestamp >= CURRENT_TIMESTAMP - INTERVAL '24 hours'
                )::NUMERIC / 24
            ) / NULLIF(COUNT(e.engagement_id)::NUMERIC / rp.hours_since_publish, 0)
            ELSE 1
        END as acceleration_factor
    FROM recent_posts rp
    LEFT JOIN engagements e ON rp.post_id = e.post_id
    GROUP BY rp.post_id, rp.title, rp.author_name, rp.category, 
             rp.publish_timestamp, rp.hours_since_publish
)
SELECT 
    post_id,
    title,
    author_name,
    category,
    publish_timestamp,
    total_engagements,
    ROUND(engagement_velocity, 2) as engagements_per_hour,
    last_24h_engagements,
    ROUND(acceleration_factor, 2) as acceleration_factor,
    CASE 
        WHEN acceleration_factor > 1.5 THEN 'Trending Up 🔥'
        WHEN acceleration_factor > 1.2 THEN 'Growing 📈'
        WHEN acceleration_factor > 0.8 THEN 'Stable 📊'
        ELSE 'Declining 📉'
    END as trend_status
FROM engagement_velocity
WHERE total_engagements > 10  -- Minimum threshold for statistical significance
ORDER BY acceleration_factor DESC, engagement_velocity DESC
LIMIT 25;


-- ============================================
-- QUERY 9: Tag Performance Analysis
-- Which tags drive the most engagement?
-- Carlos Note: Evaluates the effectiveness of content tags in driving engagement
-- ============================================
WITH tag_unnested AS (
    SELECT 
        es.post_id,
        UNNEST(es.tags) as tag,
        es.total_engagements,
        es.view_count,
        es.like_count,
        es.comment_count,
        es.share_count
    FROM engagement_summary es
    WHERE es.publish_date >= CURRENT_DATE - INTERVAL '60 days'
      AND es.tags IS NOT NULL
      AND array_length(es.tags, 1) > 0
)
SELECT 
    tag,
    COUNT(DISTINCT post_id) as post_count,
    SUM(total_engagements) as total_engagements,
    AVG(total_engagements) as avg_engagements_per_post,
    SUM(view_count) as total_views,
    SUM(like_count) as total_likes,
    SUM(comment_count) as total_comments,
    SUM(share_count) as total_shares,
    -- Engagement rate
    ROUND(
        (SUM(like_count) + SUM(comment_count) + SUM(share_count))::NUMERIC / 
        NULLIF(SUM(view_count), 0) * 100, 
        2
    ) as engagement_rate_pct
FROM tag_unnested
GROUP BY tag
HAVING COUNT(DISTINCT post_id) >= 5  -- Minimum posts threshold
ORDER BY avg_engagements_per_post DESC
LIMIT 20;


-- ============================================
-- QUERY 10: Performance Optimization Insights
-- Table statistics for query planning
-- Carlos Note: Provides key database statistics for performance monitoring
-- ============================================
SELECT 
    'Database Statistics' as metric_type,
    'Total Records' as metric_name,
    (SELECT COUNT(*) FROM engagements)::TEXT as value
UNION ALL
SELECT 
    'Database Statistics',
    'Avg Engagements per Post',
    ROUND(AVG(total_engagements), 2)::TEXT
FROM engagement_summary
UNION ALL
SELECT 
    'Performance',
    'Materialized View Size',
    pg_size_pretty(pg_total_relation_size('engagement_summary'))
UNION ALL
SELECT 
    'Performance',
    'Engagements Table Size',
    pg_size_pretty(pg_total_relation_size('engagements'))
UNION ALL
SELECT 
    'Performance',
    'Total Database Size',
    pg_size_pretty(pg_database_size(current_database()));