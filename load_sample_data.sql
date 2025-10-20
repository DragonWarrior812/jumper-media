-- ============================================
-- Sample Data Loading Script
-- Includes both provided sample data and expanded dataset
-- Created by Carlos Borraz 2025-10-19
-- ============================================

-- Clear existing data
TRUNCATE authors, users, posts, post_metadata, engagements CASCADE;

-- Reset sequences
ALTER SEQUENCE authors_author_id_seq RESTART WITH 1;
ALTER SEQUENCE users_user_id_seq RESTART WITH 501;
ALTER SEQUENCE posts_post_id_seq RESTART WITH 101;
ALTER SEQUENCE engagements_engagement_id_seq RESTART WITH 2001;

-- ============================================
-- INSERT: Authors
-- Carlos Note: Added 10 authors for better distribution
-- ============================================
INSERT INTO authors (author_id, name, joined_date, author_category) VALUES
(1, 'Alice', '2020-01-14', 'Tech'),
(2, 'Bob', '2019-06-30', 'Lifestyle'),
(3, 'Carlos', '2021-11-05', 'Tech'),
(4, 'Diana', '2020-03-22', 'Business'),
(5, 'Eva', '2021-05-10', 'Tech'),
(6, 'Frank', '2019-12-01', 'Lifestyle'),
(7, 'Grace', '2022-01-15', 'Business'),
(8, 'Henry', '2020-07-20', 'Tech'),
(9, 'Iris', '2021-08-30', 'Lifestyle'),
(10, 'Jack', '2020-11-11', 'Business');

-- ============================================
-- INSERT: Users
-- Carlos Note: Added 10 specific users plus generated 90 more for realistic engagement patterns
-- ============================================
INSERT INTO users (user_id, signup_date, country, user_segment) VALUES
(501, '2025-01-10', 'US', 'free'),
(502, '2025-02-12', 'UK', 'subscriber'),
(503, '2024-12-05', 'US', 'trial'),
(504, '2025-03-01', 'CA', 'subscriber'),
(505, '2025-04-15', 'US', 'free'),
(506, '2025-01-20', 'UK', 'subscriber'),
(507, '2025-05-10', 'DE', 'trial'),
(508, '2024-11-30', 'US', 'subscriber'),
(509, '2025-06-05', 'FR', 'free'),
(510, '2025-02-28', 'CA', 'subscriber');

-- Generate more users (simulate 100 users)
INSERT INTO users (signup_date, country, user_segment)
SELECT 
    DATE '2024-01-01' + (RANDOM() * 600)::INTEGER as signup_date,
    CASE (RANDOM() * 4)::INTEGER
        WHEN 0 THEN 'US'
        WHEN 1 THEN 'UK'
        WHEN 2 THEN 'CA'
        WHEN 3 THEN 'DE'
        ELSE 'FR'
    END as country,
    CASE (RANDOM() * 2)::INTEGER
        WHEN 0 THEN 'free'
        WHEN 1 THEN 'subscriber'
        ELSE 'trial'
    END as user_segment
FROM generate_series(1, 90);

-- ============================================
-- INSERT: Posts
-- Carlos Note: Added 3 specific posts plus generated 200 more for realistic analysis
-- ============================================
INSERT INTO posts (post_id, author_id, category, publish_timestamp, title, content_length, has_media) VALUES
(101, 1, 'Tech', '2025-08-01 10:15:00', 'Deep Dive into X', 1200, true),
(102, 2, 'Lifestyle', '2025-08-02 17:30:00', '5 Morning Routines', 800, false),
(103, 3, 'Tech', '2025-08-03 08:45:00', 'Why we love SQL', 950, true);

-- Generate additional posts for more realistic analysis (last 90 days)
INSERT INTO posts (author_id, category, publish_timestamp, title, content_length, has_media)
SELECT 
    (1 + (RANDOM() * 9)::INTEGER) as author_id,
    CASE (RANDOM() * 2)::INTEGER
        WHEN 0 THEN 'Tech'
        WHEN 1 THEN 'Lifestyle'
        ELSE 'Business'
    END as category,
    TIMESTAMP '2025-05-15 00:00:00' + (RANDOM() * INTERVAL '90 days') as publish_timestamp,
    'Generated Post Title ' || generate_series as title,
    (500 + (RANDOM() * 2000)::INTEGER) as content_length,
    RANDOM() > 0.4 as has_media
FROM generate_series(1, 200);

-- ============================================
-- INSERT: Post Metadata
-- Carlos Note: Added metadata for specific posts plus generated for all posts
-- ============================================
INSERT INTO post_metadata (post_id, tags, is_promoted, language) VALUES
(101, ARRAY['SQL', 'Optimization'], false, 'en'),
(102, ARRAY['Wellness', 'Morning'], true, 'en'),
(103, ARRAY['SQL', 'Postgres', 'Tips'], false, 'en');

-- Metadata for generated posts
INSERT INTO post_metadata (post_id, tags, is_promoted, language, seo_score)
SELECT 
    post_id,
    CASE (RANDOM() * 5)::INTEGER
        WHEN 0 THEN ARRAY['SQL', 'Database']
        WHEN 1 THEN ARRAY['Productivity', 'Tips']
        WHEN 2 THEN ARRAY['Tutorial', 'Beginner']
        WHEN 3 THEN ARRAY['Advanced', 'Expert']
        ELSE ARRAY['News', 'Updates']
    END as tags,
    RANDOM() > 0.8 as is_promoted,
    'en' as language,
    (50 + (RANDOM() * 50))::DECIMAL(5,2) as seo_score
FROM posts
WHERE post_id > 103;

-- ============================================
-- INSERT: Engagements
-- Carlos Note: Added specific engagements plus generated more realistic engagement patterns
-- ============================================
INSERT INTO engagements (engagement_id, post_id, type, user_id, engaged_timestamp) VALUES
(2001, 101, 'view', 501, '2025-08-01 10:16:00'),
(2002, 101, 'like', 502, '2025-08-01 10:17:00'),
(2003, 102, 'comment', 503, '2025-08-02 17:45:00'),
(2004, 101, 'share', 504, '2025-08-01 11:00:00'),
(2005, 103, 'view', 505, '2025-08-03 09:00:00');

-- Generate realistic engagement patterns
-- Views: Most common, immediate after publish
INSERT INTO engagements (post_id, type, user_id, engaged_timestamp)
SELECT 
    p.post_id,
    'view' as type,
    501 + (RANDOM() * 99)::INTEGER as user_id,
    p.publish_timestamp + (RANDOM() * INTERVAL '48 hours') as engaged_timestamp
FROM posts p
CROSS JOIN generate_series(1, 15) -- Average 15 views per post
WHERE RANDOM() > 0.3; -- Some variance

-- Likes: Less common than views, follow views
INSERT INTO engagements (post_id, type, user_id, engaged_timestamp)
SELECT 
    p.post_id,
    'like' as type,
    501 + (RANDOM() * 99)::INTEGER as user_id,
    p.publish_timestamp + (RANDOM() * INTERVAL '72 hours') as engaged_timestamp
FROM posts p
CROSS JOIN generate_series(1, 5) -- Average 5 likes per post
WHERE RANDOM() > 0.4;

-- Comments: Rarer than likes
INSERT INTO engagements (post_id, type, user_id, engaged_timestamp)
SELECT 
    p.post_id,
    'comment' as type,
    501 + (RANDOM() * 99)::INTEGER as user_id,
    p.publish_timestamp + (RANDOM() * INTERVAL '96 hours') as engaged_timestamp
FROM posts p
CROSS JOIN generate_series(1, 3) -- Average 3 comments per post
WHERE RANDOM() > 0.5;

-- Shares: Rarest, indicate high value
INSERT INTO engagements (post_id, type, user_id, engaged_timestamp)
SELECT 
    p.post_id,
    'share' as type,
    501 + (RANDOM() * 99)::INTEGER as user_id,
    p.publish_timestamp + (RANDOM() * INTERVAL '120 hours') as engaged_timestamp
FROM posts p
CROSS JOIN generate_series(1, 2) -- Average 2 shares per post
WHERE RANDOM() > 0.7;

-- Create some "viral" posts with exceptional engagement
WITH viral_posts AS (
    SELECT post_id, publish_timestamp 
    FROM posts 
    ORDER BY RANDOM() 
    LIMIT 10
)
INSERT INTO engagements (post_id, type, user_id, engaged_timestamp)
SELECT 
    vp.post_id,
    CASE (RANDOM() * 3)::INTEGER
        WHEN 0 THEN 'view'
        WHEN 1 THEN 'like'
        WHEN 2 THEN 'comment'
        ELSE 'share'
    END as type,
    501 + (RANDOM() * 99)::INTEGER as user_id,
    vp.publish_timestamp + (RANDOM() * INTERVAL '48 hours') as engaged_timestamp
FROM viral_posts vp
CROSS JOIN generate_series(1, 50); -- High engagement

-- ============================================
-- Refresh Materialized View
-- Carlos Note: Refreshing to include newly loaded data
-- ============================================
REFRESH MATERIALIZED VIEW engagement_summary;

-- ============================================
-- Verification Queries
-- Carlos Note: Basic counts and distribution checks
-- ============================================
SELECT 'Authors loaded:', COUNT(*) FROM authors;
SELECT 'Users loaded:', COUNT(*) FROM users;
SELECT 'Posts loaded:', COUNT(*) FROM posts;
SELECT 'Post metadata loaded:', COUNT(*) FROM post_metadata;
SELECT 'Engagements loaded:', COUNT(*) FROM engagements;
SELECT 'Engagement summary rows:', COUNT(*) FROM engagement_summary;

-- Show sample of engagement distribution
SELECT 
    type,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage
FROM engagements
GROUP BY type
ORDER BY count DESC;