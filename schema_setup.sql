-- ============================================
-- Jumper Media Analytics Database Schema
-- Optimized for large-scale analytics workloads
-- Created by Carlos Borraz 2025-10-19
-- ============================================

-- Enable necessary extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "btree_gin";

-- ============================================
-- TABLE: authors  
-- Carlos Note: I added is_active field additionally to filter out inactive authors
-- ============================================
CREATE TABLE authors (
    author_id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    joined_date DATE NOT NULL,
    author_category VARCHAR(100) NOT NULL,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indexes for authors
CREATE INDEX idx_authors_category ON authors(author_category);
CREATE INDEX idx_authors_joined_date ON authors(joined_date);
CREATE INDEX idx_authors_active ON authors(is_active) WHERE is_active = true;

-- ============================================
-- TABLE: users
-- Carlos Note: No additional fields for now
-- ============================================
CREATE TABLE users (
    user_id SERIAL PRIMARY KEY,
    signup_date DATE NOT NULL,
    country VARCHAR(3) NOT NULL,
    user_segment VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indexes for users
CREATE INDEX idx_users_segment ON users(user_segment);
CREATE INDEX idx_users_country ON users(country);
CREATE INDEX idx_users_signup ON users(signup_date);

-- ============================================
-- TABLE: posts
-- Carlos Note: No additional fields for now
-- ============================================
CREATE TABLE posts (
    post_id SERIAL PRIMARY KEY,
    author_id INTEGER NOT NULL REFERENCES authors(author_id),
    category VARCHAR(100) NOT NULL,
    publish_timestamp TIMESTAMP NOT NULL,
    title VARCHAR(500) NOT NULL,
    content_length INTEGER NOT NULL CHECK (content_length >= 0),
    has_media BOOLEAN DEFAULT false,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indexes for posts for improving query speed
CREATE INDEX idx_posts_author ON posts(author_id);
CREATE INDEX idx_posts_category ON posts(category);
CREATE INDEX idx_posts_publish_time ON posts(publish_timestamp DESC);
CREATE INDEX idx_posts_publish_date ON posts(DATE(publish_timestamp));
CREATE INDEX idx_posts_has_media ON posts(has_media) WHERE has_media = true;

-- Composite indexes for common query patterns
CREATE INDEX idx_posts_author_publish ON posts(author_id, publish_timestamp DESC);
CREATE INDEX idx_posts_category_publish ON posts(category, publish_timestamp DESC);

-- ============================================
-- TABLE: post_metadata
-- Carlos Note: I added seo_score field additionally to track SEO performance
-- ============================================
CREATE TABLE post_metadata (
    post_id INTEGER PRIMARY KEY REFERENCES posts(post_id) ON DELETE CASCADE,
    tags TEXT[] DEFAULT '{}',
    is_promoted BOOLEAN DEFAULT false,
    language VARCHAR(10) DEFAULT 'en',
    seo_score DECIMAL(5,2),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- GIN index for array operations on tags
CREATE INDEX idx_post_metadata_tags ON post_metadata USING GIN(tags);
CREATE INDEX idx_post_metadata_promoted ON post_metadata(is_promoted) WHERE is_promoted = true;
CREATE INDEX idx_post_metadata_language ON post_metadata(language);

-- ============================================
-- TABLE: engagements
-- Carlos Note: No additional fields for now. Partitioned by month for scalability
-- ============================================
CREATE TABLE engagements (
    engagement_id BIGSERIAL,
    post_id INTEGER NOT NULL REFERENCES posts(post_id),
    type VARCHAR(20) NOT NULL CHECK (type IN ('view', 'like', 'comment', 'share')),
    user_id INTEGER REFERENCES users(user_id),
    engaged_timestamp TIMESTAMP NOT NULL,
    PRIMARY KEY (engagement_id, engaged_timestamp)
) PARTITION BY RANGE (engaged_timestamp);

-- Create partitions for 2025 (extend as needed) dummy code
CREATE TABLE engagements_2025_01 PARTITION OF engagements
    FOR VALUES FROM ('2025-01-01') TO ('2025-02-01');
CREATE TABLE engagements_2025_02 PARTITION OF engagements
    FOR VALUES FROM ('2025-02-01') TO ('2025-03-01');
CREATE TABLE engagements_2025_03 PARTITION OF engagements
    FOR VALUES FROM ('2025-03-01') TO ('2025-04-01');
CREATE TABLE engagements_2025_04 PARTITION OF engagements
    FOR VALUES FROM ('2025-04-01') TO ('2025-05-01');
CREATE TABLE engagements_2025_05 PARTITION OF engagements
    FOR VALUES FROM ('2025-05-01') TO ('2025-06-01');
CREATE TABLE engagements_2025_06 PARTITION OF engagements
    FOR VALUES FROM ('2025-06-01') TO ('2025-07-01');
CREATE TABLE engagements_2025_07 PARTITION OF engagements
    FOR VALUES FROM ('2025-07-01') TO ('2025-08-01');
CREATE TABLE engagements_2025_08 PARTITION OF engagements
    FOR VALUES FROM ('2025-08-01') TO ('2025-09-01');
CREATE TABLE engagements_2025_09 PARTITION OF engagements
    FOR VALUES FROM ('2025-09-01') TO ('2025-10-01');
CREATE TABLE engagements_2025_10 PARTITION OF engagements
    FOR VALUES FROM ('2025-10-01') TO ('2025-11-01');
CREATE TABLE engagements_2025_11 PARTITION OF engagements
    FOR VALUES FROM ('2025-11-01') TO ('2025-12-01');
CREATE TABLE engagements_2025_12 PARTITION OF engagements
    FOR VALUES FROM ('2025-12-01') TO ('2026-01-01');

-- Indexes on partitioned table (applied to all partitions)
CREATE INDEX idx_engagements_post ON engagements(post_id);
CREATE INDEX idx_engagements_user ON engagements(user_id);
CREATE INDEX idx_engagements_type ON engagements(type);
CREATE INDEX idx_engagements_timestamp ON engagements(engaged_timestamp DESC);
CREATE INDEX idx_engagements_post_type ON engagements(post_id, type);

-- ============================================
-- MATERIALIZED VIEW: engagement_summary
-- Pre-aggregated metrics for fast dashboard queries
-- Carlos Note: I added author_name, publish_date, plublish_hour, publish_dow fields for better readability in reports
-- ============================================
CREATE MATERIALIZED VIEW engagement_summary AS
SELECT 
    p.post_id,
    p.author_id,
    a.name as author_name,
    p.category,
    p.publish_timestamp,
    DATE(p.publish_timestamp) as publish_date,
    EXTRACT(HOUR FROM p.publish_timestamp) as publish_hour,
    EXTRACT(DOW FROM p.publish_timestamp) as publish_dow,
    p.content_length,
    p.has_media,
    pm.tags,
    pm.is_promoted,
    COUNT(DISTINCT CASE WHEN e.type = 'view' THEN e.engagement_id END) as view_count,
    COUNT(DISTINCT CASE WHEN e.type = 'like' THEN e.engagement_id END) as like_count,
    COUNT(DISTINCT CASE WHEN e.type = 'comment' THEN e.engagement_id END) as comment_count,
    COUNT(DISTINCT CASE WHEN e.type = 'share' THEN e.engagement_id END) as share_count,
    COUNT(DISTINCT e.engagement_id) as total_engagements,
    COUNT(DISTINCT e.user_id) as unique_users
FROM posts p
LEFT JOIN authors a ON p.author_id = a.author_id
LEFT JOIN post_metadata pm ON p.post_id = pm.post_id
LEFT JOIN engagements e ON p.post_id = e.post_id
GROUP BY p.post_id, a.name, p.category, p.publish_timestamp, 
         p.content_length, p.has_media, pm.tags, pm.is_promoted;

CREATE UNIQUE INDEX idx_engagement_summary_post ON engagement_summary(post_id);
CREATE INDEX idx_engagement_summary_author ON engagement_summary(author_id);
CREATE INDEX idx_engagement_summary_category ON engagement_summary(category);
CREATE INDEX idx_engagement_summary_date ON engagement_summary(publish_date DESC);

-- ============================================
-- TRIGGERS: Update timestamps
-- Carlos Note: This trigger updates the updated_at field on authors table
-- ============================================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_authors_updated_at
    BEFORE UPDATE ON authors
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ============================================
-- HELPER FUNCTION: Refresh materialized view
-- Carlos Note: This function allows concurrent refreshes to minimize downtime
-- ============================================
CREATE OR REPLACE FUNCTION refresh_engagement_summary()
RETURNS void AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY engagement_summary;
END;
$$ LANGUAGE plpgsql;

-- ==================================================
-- COMMENTS: Descriptions for tables and functions
-- ==================================================
COMMENT ON TABLE engagements IS 'Partitioned by month for optimal query performance on time-series data';
COMMENT ON MATERIALIZED VIEW engagement_summary IS 'Pre-aggregated engagement metrics. Refresh periodically for up-to-date dashboard data';
COMMENT ON FUNCTION refresh_engagement_summary() IS 'Refreshes the engagement_summary materialized view concurrently';