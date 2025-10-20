# Created By Carlos Borraz  2025-10-19
# Carlos Note: This Dockerfile sets up a FastAPI application for Jumper Media Analytics. It installs necessary dependencies, copies the application code, and configures the container to run the API service. It also includes health checks and creates directories for logs and visualizations. 

FROM python:3.11-slim

# Set working directory
WORKDIR /app

# Install system dependencies
RUN apt-get update && apt-get install -y \
    postgresql-client \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements first for better caching
COPY requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY . .

# Create directory for logs and outputs
RUN mkdir -p /app/logs /app/visualizations

# Set environment variables
ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1

# Expose port
EXPOSE 8000

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD curl -f http://localhost:8000/ || exit 1

# Run the application
CMD ["uvicorn", "api_service:app", "--host", "0.0.0.0", "--port", "8000"]