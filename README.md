# Jumper Media Analytics Platform (Senior Developer assignment)

This is a production-ready analytics platform for content engagement tracking and insights.

## 🚀 Quick Start

### Using Docker (Recommended)

```bash
# Start all services
docker-compose up -d
```

### Local Setup

```bash
# 1. Setup database
createdb jumper_media
psql -d jumper_media -f schema_setup.sql
psql -d jumper_media -f load_sample_data.sql

# 2. Install Python dependencies
pip install -r requirements.txt

# 3. Start API
uvicorn api_service:app --reload
```

## 📊 Features

- **Optimized Database**: Partitioned tables, materialized views, strategic indexes
- **10+ Analytics Queries**: Top authors, time patterns, trending content, more
- **Interactive Dashboards**: 6 visualizations with Plotly
- **RESTful API**: 8 endpoints for real-time analytics
- **Docker Deployment**: One-command setup with health checks

## 📁 Project Files

- `schema_setup.sql` - Database schema
- `load_sample_data.sql` - Sample data (200+ posts, 5000+ engagements)
- `analytical_queries.sql` - Analytical queries with optimization notes
- `visualization_dashboard.py` - Dashboard generator
- `api_service.py` - FastAPI microservice
- `docker-compose.yml` - Container orchestration
- `test_api.py` - Need to be completed

## 🔍 Key Endpoints

```bash
# Get top authors
curl http://localhost:8000/api/v1/authors/top?limit=10

# Get post engagement
curl http://localhost:8000/api/v1/posts/101/engagement

# Get trending posts
curl http://localhost:8000/api/v1/posts/trending?hours=24

# Compare trends
curl http://localhost:8000/api/v1/posts/101/trends?days=7
```

## 📈 Generate Dashboard

```bash
# Run dashboard generator
python visualization_dashboard.py

# Open generated file
open jumper_media_dashboard.html
```
**Built for the Jumper Media By Carlos Borraz**