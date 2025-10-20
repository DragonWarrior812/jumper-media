"""
Jumper Media Analytics API
FastAPI-based microservice for engagement analytics
Created by Carlos Borraz  2025-10-19
Carlos Note: - This API provides endpoints for retrieving and analyzing content engagement metrics such as views, likes, comments, and shares. It supports real-time data access, trend analysis, and author performance insights.
             - And I will use FastAPI for building the API and PostgreSQL for the database.
"""

from fastapi import FastAPI, HTTPException, Query, Depends
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from typing import List, Optional, Dict, Any
from datetime import datetime, timedelta
from enum import Enum
import psycopg2
from psycopg2.extras import RealDictCursor
from contextlib import contextmanager
import os
from functools import lru_cache

# ========================================
# Configuration
# ========================================

class Settings(BaseModel):
    """Application settings"""
    database_url: str = os.getenv("DATABASE_URL", "postgresql://root:123456!@#@localhost:5432/jumper_media")
    api_title: str = "Jumper Media Analytics API"
    api_version: str = "1.0.0"
    cors_origins: List[str] = ["*"]
    cache_ttl: int = 300  # 5 minutes


@lru_cache()
def get_settings() -> Settings:
    """Get cached settings"""
    return Settings()


# ========================================
# Database Connection Pool
# ========================================

class DatabasePool:
    """Simple database connection pool"""
    
    def __init__(self, connection_string: str, min_conn: int = 2, max_conn: int = 10):
        self.connection_string = connection_string
        self.min_conn = min_conn
        self.max_conn = max_conn
        self._pool = []
        self._initialize_pool()
    
    def _initialize_pool(self):
        """Initialize connection pool"""
        for _ in range(self.min_conn):
            conn = psycopg2.connect(self.connection_string)
            self._pool.append(conn)
    
    @contextmanager
    def get_connection(self):
        """Get connection from pool"""
        if self._pool:
            conn = self._pool.pop()
        else:
            conn = psycopg2.connect(self.connection_string)
        
        try:
            yield conn
            conn.commit()
        except Exception as e:
            conn.rollback()
            raise e
        finally:
            if len(self._pool) < self.max_conn:
                self._pool.append(conn)
            else:
                conn.close()


# Initialize pool (in production, use proper connection pooling like pgbouncer)
db_pool = None


def get_db_pool():
    """Dependency for database pool"""
    global db_pool
    if db_pool is None:
        settings = get_settings()
        db_pool = DatabasePool(settings.database_url)
    return db_pool


# ========================================
# Models
# ========================================

class EngagementType(str, Enum):
    """Engagement type enumeration"""
    VIEW = "view"
    LIKE = "like"
    COMMENT = "comment"
    SHARE = "share"


class EngagementMetrics(BaseModel):
    """Engagement metrics response model"""
    post_id: int
    title: str
    author_name: str
    category: str
    publish_date: datetime
    views: int
    likes: int
    comments: int
    shares: int
    total_engagements: int
    engagement_rate: float = Field(description="(likes+comments+shares)/views * 100")


class AuthorMetrics(BaseModel):
    """Author performance metrics"""
    author_id: int
    author_name: str
    category: str
    post_count: int
    total_views: int
    total_likes: int
    total_comments: int
    total_shares: int
    total_engagements: int
    avg_engagements_per_post: float
    engagement_rate: float


class TrendComparison(BaseModel):
    """Trend comparison between periods"""
    current_period: Dict[str, Any]
    previous_period: Dict[str, Any]
    change_percent: Dict[str, float]
    trend: str = Field(description="up, down, or stable")


class TimePattern(BaseModel):
    """Time-based engagement pattern"""
    hour: Optional[int] = None
    day_of_week: Optional[int] = None
    avg_engagements: float
    post_count: int


# ========================================
# FastAPI Application
# ========================================

app = FastAPI(
    title=get_settings().api_title,
    version=get_settings().api_version,
    description="Real-time analytics API for content engagement metrics"
)

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=get_settings().cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ========================================
# Helper Functions
# ========================================

def execute_query(query: str, params: tuple = None) -> List[Dict]:
    """Execute query and return results as list of dicts"""
    pool = get_db_pool()
    with pool.get_connection() as conn:
        with conn.cursor(cursor_factory=RealDictCursor) as cursor:
            cursor.execute(query, params or ())
            return [dict(row) for row in cursor.fetchall()]


def calculate_change_percent(current: float, previous: float) -> float:
    """Calculate percentage change"""
    if previous == 0:
        return 100.0 if current > 0 else 0.0
    return ((current - previous) / previous) * 100


# ========================================
# API Endpoints
# ========================================

@app.get("/")
async def root():
    """API health check and info"""
    return {
        "service": "Jumper Media Analytics API",
        "version": get_settings().api_version,
        "status": "healthy",
        "timestamp": datetime.now().isoformat()
    }


@app.get("/api/v1/posts/{post_id}/engagement", response_model=EngagementMetrics)
async def get_post_engagement(post_id: int):
    """
    Get engagement metrics for a specific post
    
    - **post_id**: Unique post identifier
    """
    query = """
    SELECT 
        es.post_id,
        p.title,
        es.author_name,
        es.category,
        es.publish_timestamp as publish_date,
        es.view_count as views,
        es.like_count as likes,
        es.comment_count as comments,
        es.share_count as shares,
        es.total_engagements,
        CASE 
            WHEN es.view_count > 0 
            THEN ((es.like_count + es.comment_count + es.share_count)::NUMERIC / es.view_count * 100)
            ELSE 0 
        END as engagement_rate
    FROM engagement_summary es
    JOIN posts p ON es.post_id = p.post_id
    WHERE es.post_id = %s
    """
    
    results = execute_query(query, (post_id,))
    
    if not results:
        raise HTTPException(status_code=404, detail=f"Post {post_id} not found")
    
    return results[0]


@app.get("/api/v1/posts/{post_id}/trends", response_model=TrendComparison)
async def get_post_trends(
    post_id: int,
    days: int = Query(default=7, ge=1, le=30, description="Number of days for current period")
):
    """
    Compare post engagement trends between current and previous period
    
    - **post_id**: Unique post identifier
    - **days**: Days to compare (default: 7)
    """
    query = """
    WITH current_period AS (
        SELECT 
            COUNT(*) as engagements,
            COUNT(DISTINCT CASE WHEN type = 'view' THEN engagement_id END) as views,
            COUNT(DISTINCT CASE WHEN type = 'like' THEN engagement_id END) as likes,
            COUNT(DISTINCT CASE WHEN type = 'comment' THEN engagement_id END) as comments,
            COUNT(DISTINCT CASE WHEN type = 'share' THEN engagement_id END) as shares
        FROM engagements
        WHERE post_id = %s
          AND engaged_timestamp >= NOW() - INTERVAL '%s days'
    ),
    previous_period AS (
        SELECT 
            COUNT(*) as engagements,
            COUNT(DISTINCT CASE WHEN type = 'view' THEN engagement_id END) as views,
            COUNT(DISTINCT CASE WHEN type = 'like' THEN engagement_id END) as likes,
            COUNT(DISTINCT CASE WHEN type = 'comment' THEN engagement_id END) as comments,
            COUNT(DISTINCT CASE WHEN type = 'share' THEN engagement_id END) as shares
        FROM engagements
        WHERE post_id = %s
          AND engaged_timestamp >= NOW() - INTERVAL '%s days'
          AND engaged_timestamp < NOW() - INTERVAL '%s days'
    )
    SELECT 
        row_to_json(cp.*) as current_period,
        row_to_json(pp.*) as previous_period
    FROM current_period cp, previous_period pp
    """
    
    results = execute_query(query, (post_id, days, post_id, days * 2, days))
    
    if not results:
        raise HTTPException(status_code=404, detail=f"No data found for post {post_id}")
    
    current = results[0]['current_period']
    previous = results[0]['previous_period']
    
    # Calculate changes
    change_percent = {
        'engagements': calculate_change_percent(current['engagements'], previous['engagements']),
        'views': calculate_change_percent(current['views'], previous['views']),
        'likes': calculate_change_percent(current['likes'], previous['likes']),
        'comments': calculate_change_percent(current['comments'], previous['comments']),
        'shares': calculate_change_percent(current['shares'], previous['shares'])
    }
    
    # Determine trend
    avg_change = sum(change_percent.values()) / len(change_percent)
    if avg_change > 10:
        trend = "up"
    elif avg_change < -10:
        trend = "down"
    else:
        trend = "stable"
    
    return TrendComparison(
        current_period=current,
        previous_period=previous,
        change_percent=change_percent,
        trend=trend
    )


@app.get("/api/v1/authors/{author_id}/metrics", response_model=AuthorMetrics)
async def get_author_metrics(
    author_id: int,
    days: int = Query(default=30, ge=1, le=365, description="Number of days to analyze")
):
    """
    Get comprehensive metrics for a specific author
    
    - **author_id**: Unique author identifier
    - **days**: Analysis period in days (default: 30)
    """
    query = """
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
        CASE 
            WHEN SUM(es.view_count) > 0 
            THEN ((SUM(es.like_count) + SUM(es.comment_count) + SUM(es.share_count))::NUMERIC 
                  / SUM(es.view_count) * 100)
            ELSE 0 
        END as engagement_rate
    FROM engagement_summary es
    WHERE es.author_id = %s
      AND es.publish_date >= CURRENT_DATE - INTERVAL '%s days'
    GROUP BY es.author_id, es.author_name, es.category
    """
    
    results = execute_query(query, (author_id, days))
    
    if not results:
        raise HTTPException(status_code=404, detail=f"Author {author_id} not found or no data in period")
    
    return results[0]


@app.get("/api/v1/authors/top", response_model=List[AuthorMetrics])
async def get_top_authors(
    days: int = Query(default=30, ge=1, le=365),
    limit: int = Query(default=10, ge=1, le=100),
    category: Optional[str] = Query(default=None, description="Filter by category")
):
    """
    Get top performing authors by engagement
    
    - **days**: Analysis period in days
    - **limit**: Number of authors to return
    - **category**: Optional category filter
    """
    category_filter = "AND es.category = %s" if category else ""
    params = (days, category, limit) if category else (days, limit)
    
    query = f"""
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
        CASE 
            WHEN SUM(es.view_count) > 0 
            THEN ((SUM(es.like_count) + SUM(es.comment_count) + SUM(es.share_count))::NUMERIC 
                  / SUM(es.view_count) * 100)
            ELSE 0 
        END as engagement_rate
    FROM engagement_summary es
    WHERE es.publish_date >= CURRENT_DATE - INTERVAL '%s days'
    {category_filter}
    GROUP BY es.author_id, es.author_name, es.category
    ORDER BY total_engagements DESC
    LIMIT %s
    """
    
    results = execute_query(query, params)
    return results


@app.get("/api/v1/engagement/patterns/hourly", response_model=List[TimePattern])
async def get_hourly_patterns(
    days: int = Query(default=60, ge=7, le=365)
):
    """
    Get engagement patterns by hour of day
    
    - **days**: Analysis period in days
    """
    query = """
    SELECT 
        publish_hour as hour,
        NULL as day_of_week,
        AVG(total_engagements) as avg_engagements,
        COUNT(*) as post_count
    FROM engagement_summary
    WHERE publish_date >= CURRENT_DATE - INTERVAL '%s days'
    GROUP BY publish_hour
    ORDER BY publish_hour
    """
    
    results = execute_query(query, (days,))
    return results


@app.get("/api/v1/engagement/patterns/daily", response_model=List[TimePattern])
async def get_daily_patterns(
    days: int = Query(default=60, ge=7, le=365)
):
    """
    Get engagement patterns by day of week
    
    - **days**: Analysis period in days
    """
    query = """
    SELECT 
        NULL as hour,
        publish_dow as day_of_week,
        AVG(total_engagements) as avg_engagements,
        COUNT(*) as post_count
    FROM engagement_summary
    WHERE publish_date >= CURRENT_DATE - INTERVAL '%s days'
    GROUP BY publish_dow
    ORDER BY publish_dow
    """
    
    results = execute_query(query, (days,))
    return results


@app.get("/api/v1/posts/trending")
async def get_trending_posts(
    hours: int = Query(default=24, ge=1, le=168, description="Hours to analyze"),
    limit: int = Query(default=10, ge=1, le=50)
):
    """
    Get currently trending posts based on recent engagement velocity
    
    - **hours**: Time window in hours (default: 24)
    - **limit**: Number of posts to return
    """
    query = """
    WITH recent_engagement AS (
        SELECT 
            p.post_id,
            p.title,
            a.name as author_name,
            p.category,
            p.publish_timestamp,
            COUNT(e.engagement_id) as recent_engagements,
            COUNT(e.engagement_id)::NUMERIC / %s as engagement_velocity
        FROM posts p
        JOIN authors a ON p.author_id = a.author_id
        LEFT JOIN engagements e ON p.post_id = e.post_id
            AND e.engaged_timestamp >= NOW() - INTERVAL '%s hours'
        WHERE p.publish_timestamp >= NOW() - INTERVAL '7 days'
        GROUP BY p.post_id, p.title, a.name, p.category, p.publish_timestamp
        HAVING COUNT(e.engagement_id) > 5
    )
    SELECT *
    FROM recent_engagement
    ORDER BY engagement_velocity DESC
    LIMIT %s
    """
    
    results = execute_query(query, (hours, hours, limit))
    return results


# ========================================
# Startup/Shutdown Events
# ========================================

@app.on_event("startup")
async def startup_event():
    """Initialize resources on startup"""
    print("🚀 Jumper Media Analytics API starting up...")
    print(f"📊 Version: {get_settings().api_version}")


@app.on_event("shutdown")
async def shutdown_event():
    """Cleanup resources on shutdown"""
    print("👋 Shutting down Jumper Media Analytics API...")


# ========================================
# Run Server
# ========================================

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "api_service:app",
        host="0.0.0.0",
        port=8000,
        reload=True,
        log_level="info"
    )