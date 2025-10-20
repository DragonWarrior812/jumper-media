"""
Jumper Media Analytics Dashboard
Interactive visualizations for engagement data
Created by Carlos Borraz  2025-10-19
"""

import psycopg2
import pandas as pd
import plotly.graph_objects as go
import plotly.express as px
from plotly.subplots import make_subplots
import numpy as np
from datetime import datetime, timedelta
import seaborn as sns
import matplotlib.pyplot as plt
from typing import Dict, List, Tuple

# Database configuration
DB_CONFIG = {
    'host': 'localhost',
    'database': 'jumper_media',
    'user': 'root',
    'password': '123456!@#',
    'port': 5432
}


class EngagementDashboard:
    """Main dashboard class for analytics visualizations"""
    
    def __init__(self, db_config: Dict):
        """Initialize dashboard with database connection"""
        self.conn = psycopg2.connect(**db_config)
        self.cursor = self.conn.cursor()
        
    def __del__(self):
        """Clean up database connection"""
        if hasattr(self, 'cursor'):
            self.cursor.close()
        if hasattr(self, 'conn'):
            self.conn.close()
    
    def execute_query(self, query: str) -> pd.DataFrame:
        """Execute SQL query and return DataFrame"""
        return pd.read_sql_query(query, self.conn)
    
    # ========================================
    # Data Extraction Methods
    # ========================================
    
    def get_author_performance(self, days: int = 30) -> pd.DataFrame:
        """Get author performance metrics"""
        query = f"""
        SELECT 
            es.author_name,
            es.category,
            COUNT(DISTINCT es.post_id) as post_count,
            SUM(es.view_count) as total_views,
            SUM(es.like_count) as total_likes,
            SUM(es.comment_count) as total_comments,
            SUM(es.share_count) as total_shares,
            SUM(es.total_engagements) as total_engagements,
            AVG(es.total_engagements) as avg_engagements_per_post
        FROM engagement_summary es
        WHERE es.publish_date >= CURRENT_DATE - INTERVAL '{days} days'
        GROUP BY es.author_name, es.category
        ORDER BY total_engagements DESC
        """
        return self.execute_query(query)
    
    def get_time_patterns(self) -> pd.DataFrame:
        """Get time-of-day and day-of-week patterns"""
        query = """
        SELECT 
            es.publish_hour,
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
            COUNT(DISTINCT es.post_id) as post_count,
            AVG(es.total_engagements) as avg_engagements
        FROM engagement_summary es
        WHERE es.publish_date >= CURRENT_DATE - INTERVAL '60 days'
        GROUP BY es.publish_hour, es.publish_dow
        ORDER BY es.publish_dow, es.publish_hour
        """
        return self.execute_query(query)
    
    def get_engagement_trends(self) -> pd.DataFrame:
        """Get daily engagement trends"""
        query = """
        SELECT 
            es.publish_date,
            es.category,
            COUNT(DISTINCT es.post_id) as posts_published,
            SUM(es.view_count) as total_views,
            SUM(es.like_count) as total_likes,
            SUM(es.comment_count) as total_comments,
            SUM(es.share_count) as total_shares,
            SUM(es.total_engagements) as total_engagements
        FROM engagement_summary es
        WHERE es.publish_date >= CURRENT_DATE - INTERVAL '90 days'
        GROUP BY es.publish_date, es.category
        ORDER BY es.publish_date, es.category
        """
        return self.execute_query(query)
    
    def get_volume_vs_engagement(self) -> pd.DataFrame:
        """Get author volume vs engagement for scatter plot"""
        query = """
        SELECT 
            es.author_name,
            es.category,
            COUNT(DISTINCT es.post_id) as post_count,
            AVG(es.total_engagements) as avg_engagements,
            SUM(es.total_engagements) as total_engagements,
            AVG(es.view_count) as avg_views,
            CASE 
                WHEN SUM(es.view_count) > 0 
                THEN (SUM(es.like_count) + SUM(es.comment_count) + SUM(es.share_count))::NUMERIC 
                     / SUM(es.view_count) * 100
                ELSE 0 
            END as engagement_rate
        FROM engagement_summary es
        WHERE es.publish_date >= CURRENT_DATE - INTERVAL '90 days'
        GROUP BY es.author_name, es.category
        HAVING COUNT(DISTINCT es.post_id) >= 3
        """
        return self.execute_query(query)
    
    def get_content_characteristics(self) -> pd.DataFrame:
        """Get performance by content characteristics"""
        query = """
        SELECT 
            es.has_media,
            pm.is_promoted,
            CASE 
                WHEN es.content_length < 500 THEN 'Short'
                WHEN es.content_length BETWEEN 500 AND 1000 THEN 'Medium'
                WHEN es.content_length BETWEEN 1000 AND 1500 THEN 'Long'
                ELSE 'Very Long'
            END as content_length,
            COUNT(*) as post_count,
            AVG(es.total_engagements) as avg_engagements,
            AVG(es.view_count) as avg_views
        FROM engagement_summary es
        JOIN post_metadata pm ON es.post_id = pm.post_id
        WHERE es.publish_date >= CURRENT_DATE - INTERVAL '60 days'
        GROUP BY es.has_media, pm.is_promoted, content_length
        """
        return self.execute_query(query)
    
    # ========================================
    # Visualization Methods
    # ========================================
    
    def create_author_performance_chart(self) -> go.Figure:
        """Create horizontal bar chart for top authors"""
        df = self.get_author_performance(30)
        df_top = df.head(15)
        
        fig = go.Figure()
        
        # Add bars for different engagement types
        fig.add_trace(go.Bar(
            y=df_top['author_name'],
            x=df_top['total_views'],
            name='Views',
            orientation='h',
            marker=dict(color='#3498db')
        ))
        
        fig.add_trace(go.Bar(
            y=df_top['author_name'],
            x=df_top['total_likes'],
            name='Likes',
            orientation='h',
            marker=dict(color='#e74c3c')
        ))
        
        fig.add_trace(go.Bar(
            y=df_top['author_name'],
            x=df_top['total_comments'],
            name='Comments',
            orientation='h',
            marker=dict(color='#2ecc71')
        ))
        
        fig.add_trace(go.Bar(
            y=df_top['author_name'],
            x=df_top['total_shares'],
            name='Shares',
            orientation='h',
            marker=dict(color='#f39c12')
        ))
        
        fig.update_layout(
            title='Top 15 Authors by Engagement (Last 30 Days)',
            xaxis_title='Engagement Count',
            yaxis_title='Author',
            barmode='stack',
            height=600,
            hovermode='y unified',
            template='plotly_white'
        )
        
        return fig
    
    def create_heatmap_engagement(self) -> go.Figure:
        """Create heatmap for time-of-day and day-of-week patterns"""
        df = self.get_time_patterns()
        
        # Pivot data for heatmap
        heatmap_data = df.pivot_table(
            values='avg_engagements',
            index='publish_hour',
            columns='day_name',
            aggfunc='mean'
        )
        
        # Reorder columns for proper day sequence
        day_order = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 
                     'Friday', 'Saturday', 'Sunday']
        heatmap_data = heatmap_data[[col for col in day_order if col in heatmap_data.columns]]
        
        fig = go.Figure(data=go.Heatmap(
            z=heatmap_data.values,
            x=heatmap_data.columns,
            y=heatmap_data.index,
            colorscale='RdYlGn',
            hoverongaps=False,
            hovertemplate='Day: %{x}<br>Hour: %{y}<br>Avg Engagement: %{z:.1f}<extra></extra>'
        ))
        
        fig.update_layout(
            title='Engagement Heatmap by Day and Hour',
            xaxis_title='Day of Week',
            yaxis_title='Hour of Day',
            height=600,
            template='plotly_white'
        )
        
        return fig
    
    def create_trend_chart(self) -> go.Figure:
        """Create line chart for engagement trends over time"""
        df = self.get_engagement_trends()
        
        fig = go.Figure()
        
        for category in df['category'].unique():
            cat_data = df[df['category'] == category]
            
            fig.add_trace(go.Scatter(
                x=cat_data['publish_date'],
                y=cat_data['total_engagements'],
                mode='lines+markers',
                name=category,
                line=dict(width=2),
                marker=dict(size=4)
            ))
        
        fig.update_layout(
            title='Engagement Trends by Category (Last 90 Days)',
            xaxis_title='Date',
            yaxis_title='Total Engagements',
            height=500,
            hovermode='x unified',
            template='plotly_white',
            legend=dict(
                orientation="h",
                yanchor="bottom",
                y=1.02,
                xanchor="right",
                x=1
            )
        )
        
        return fig
    
    def create_volume_vs_engagement_scatter(self) -> go.Figure:
        """Create scatter plot for volume vs engagement analysis"""
        df = self.get_volume_vs_engagement()
        
        fig = px.scatter(
            df,
            x='post_count',
            y='avg_engagements',
            size='total_engagements',
            color='category',
            hover_data=['author_name', 'engagement_rate'],
            labels={
                'post_count': 'Number of Posts',
                'avg_engagements': 'Average Engagements per Post',
                'category': 'Category'
            },
            title='Author Performance: Volume vs Engagement Quality'
        )
        
        # Add quadrant lines
        median_posts = df['post_count'].median()
        median_engagement = df['avg_engagements'].median()
        
        fig.add_hline(
            y=median_engagement, 
            line_dash="dash", 
            line_color="gray",
            annotation_text="Median Engagement"
        )
        fig.add_vline(
            x=median_posts, 
            line_dash="dash", 
            line_color="gray",
            annotation_text="Median Volume"
        )
        
        # Add annotations for quadrants
        fig.add_annotation(
            x=median_posts * 1.5,
            y=median_engagement * 1.5,
            text="⭐ High Volume<br>High Engagement",
            showarrow=False,
            bgcolor="rgba(46, 204, 113, 0.2)"
        )
        
        fig.add_annotation(
            x=median_posts * 0.5,
            y=median_engagement * 1.5,
            text="💎 Quality<br>Focus",
            showarrow=False,
            bgcolor="rgba(52, 152, 219, 0.2)"
        )
        
        fig.add_annotation(
            x=median_posts * 1.5,
            y=median_engagement * 0.5,
            text="⚠️ Opportunity<br>Area",
            showarrow=False,
            bgcolor="rgba(231, 76, 60, 0.2)"
        )
        
        fig.update_layout(
            height=600,
            template='plotly_white',
            hovermode='closest'
        )
        
        return fig
    
    def create_content_characteristics_chart(self) -> go.Figure:
        """Create grouped bar chart for content characteristics"""
        df = self.get_content_characteristics()
        
        fig = make_subplots(
            rows=1, cols=2,
            subplot_titles=('By Media Presence', 'By Promotion Status')
        )
        
        # By media
        media_data = df.groupby('has_media').agg({
            'avg_engagements': 'mean',
            'post_count': 'sum'
        }).reset_index()
        
        fig.add_trace(
            go.Bar(
                x=media_data['has_media'].map({True: 'With Media', False: 'No Media'}),
                y=media_data['avg_engagements'],
                name='Avg Engagements',
                marker_color='#3498db',
                text=media_data['avg_engagements'].round(1),
                textposition='auto'
            ),
            row=1, col=1
        )
        
        # By promotion
        promo_data = df.groupby('is_promoted').agg({
            'avg_engagements': 'mean',
            'post_count': 'sum'
        }).reset_index()
        
        fig.add_trace(
            go.Bar(
                x=promo_data['is_promoted'].map({True: 'Promoted', False: 'Organic'}),
                y=promo_data['avg_engagements'],
                name='Avg Engagements',
                marker_color='#e74c3c',
                text=promo_data['avg_engagements'].round(1),
                textposition='auto',
                showlegend=False
            ),
            row=1, col=2
        )
        
        fig.update_layout(
            title_text='Content Performance by Characteristics',
            height=400,
            template='plotly_white'
        )
        
        fig.update_yaxes(title_text="Average Engagements", row=1, col=1)
        fig.update_yaxes(title_text="Average Engagements", row=1, col=2)
        
        return fig
    
    def create_funnel_analysis(self) -> go.Figure:
        """Create funnel chart for engagement conversion"""
        query = """
        SELECT 
            SUM(view_count) as views,
            SUM(like_count) as likes,
            SUM(comment_count) as comments,
            SUM(share_count) as shares
        FROM engagement_summary
        WHERE publish_date >= CURRENT_DATE - INTERVAL '30 days'
        """
        df = self.execute_query(query)
        
        funnel_data = [
            ('Views', df['views'].iloc[0]),
            ('Likes', df['likes'].iloc[0]),
            ('Comments', df['comments'].iloc[0]),
            ('Shares', df['shares'].iloc[0])
        ]
        
        fig = go.Figure(go.Funnel(
            y=[item[0] for item in funnel_data],
            x=[item[1] for item in funnel_data],
            textinfo="value+percent initial",
            marker=dict(
                color=['#3498db', '#e74c3c', '#2ecc71', '#f39c12']
            )
        ))
        
        fig.update_layout(
            title='Engagement Funnel (Last 30 Days)',
            height=500,
            template='plotly_white'
        )
        
        return fig
    
    # ========================================
    # Dashboard Generation
    # ========================================
    
    def generate_html_dashboard(self, output_file: str = 'engagement_dashboard.html'):
        """Generate complete HTML dashboard with all visualizations"""
        
        # Create all visualizations
        fig1 = self.create_author_performance_chart()
        fig2 = self.create_heatmap_engagement()
        fig3 = self.create_trend_chart()
        fig4 = self.create_volume_vs_engagement_scatter()
        fig5 = self.create_content_characteristics_chart()
        fig6 = self.create_funnel_analysis()
        
        # Create HTML with all charts
        html_content = f"""
        <!DOCTYPE html>
        <html>
        <head>
            <title>Jumper Media Analytics Dashboard</title>
            <script src="https://cdn.plot.ly/plotly-latest.min.js"></script>
            <style>
                body {{
                    font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
                    margin: 0;
                    padding: 20px;
                    background-color: #f5f5f5;
                }}
                .header {{
                    background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                    color: white;
                    padding: 30px;
                    border-radius: 10px;
                    margin-bottom: 30px;
                    box-shadow: 0 4px 6px rgba(0,0,0,0.1);
                }}
                .header h1 {{
                    margin: 0;
                    font-size: 2.5em;
                }}
                .header p {{
                    margin: 10px 0 0 0;
                    opacity: 0.9;
                }}
                .chart-container {{
                    background: white;
                    padding: 20px;
                    margin-bottom: 30px;
                    border-radius: 10px;
                    box-shadow: 0 2px 4px rgba(0,0,0,0.1);
                }}
                .stats-grid {{
                    display: grid;
                    grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
                    gap: 20px;
                    margin-bottom: 30px;
                }}
                .stat-card {{
                    background: white;
                    padding: 20px;
                    border-radius: 10px;
                    box-shadow: 0 2px 4px rgba(0,0,0,0.1);
                    text-align: center;
                }}
                .stat-card h3 {{
                    margin: 0;
                    color: #666;
                    font-size: 0.9em;
                    text-transform: uppercase;
                }}
                .stat-card .value {{
                    font-size: 2.5em;
                    font-weight: bold;
                    margin: 10px 0;
                    background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                    -webkit-background-clip: text;
                    -webkit-text-fill-color: transparent;
                }}
            </style>
        </head>
        <body>
            <div class="header">
                <h1>📊 Jumper Media Analytics Dashboard</h1>
                <p>Real-time insights into content performance and user engagement</p>
                <p>Generated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}</p>
            </div>
            
            <div class="chart-container">
                <div id="chart1"></div>
            </div>
            
            <div class="chart-container">
                <div id="chart2"></div>
            </div>
            
            <div class="chart-container">
                <div id="chart3"></div>
            </div>
            
            <div class="chart-container">
                <div id="chart4"></div>
            </div>
            
            <div class="chart-container">
                <div id="chart5"></div>
            </div>
            
            <div class="chart-container">
                <div id="chart6"></div>
            </div>
            
            <script>
                {fig1.to_html(include_plotlyjs=False, div_id='chart1')}
                {fig2.to_html(include_plotlyjs=False, div_id='chart2')}
                {fig3.to_html(include_plotlyjs=False, div_id='chart3')}
                {fig4.to_html(include_plotlyjs=False, div_id='chart4')}
                {fig5.to_html(include_plotlyjs=False, div_id='chart5')}
                {fig6.to_html(include_plotlyjs=False, div_id='chart6')}
            </script>
        </body>
        </html>
        """
        
        with open(output_file, 'w', encoding='utf-8') as f:
            f.write(html_content)
        
        print(f"Dashboard generated successfully: {output_file}")
        return output_file


# ========================================
# Standalone Visualization Functions
# ========================================

def create_static_visualizations(db_config: Dict, output_dir: str = './visualizations'):
    """Create static PNG visualizations using matplotlib/seaborn"""
    import os
    os.makedirs(output_dir, exist_ok=True)
    
    dashboard = EngagementDashboard(db_config)
    
    # Set style
    plt.style.use('seaborn-v0_8-darkgrid')
    sns.set_palette("husl")
    
    # 1. Category performance comparison
    df_cat = dashboard.execute_query("""
        SELECT 
            category,
            AVG(total_engagements) as avg_engagements,
            COUNT(*) as post_count
        FROM engagement_summary
        WHERE publish_date >= CURRENT_DATE - INTERVAL '60 days'
        GROUP BY category
    """)
    
    fig, ax = plt.subplots(figsize=(12, 6))
    x = np.arange(len(df_cat))
    width = 0.35
    
    ax.bar(x - width/2, df_cat['avg_engagements'], width, label='Avg Engagements', color='#3498db')
    ax.bar(x + width/2, df_cat['post_count'], width, label='Post Count', color='#e74c3c')
    
    ax.set_xlabel('Category', fontsize=12)
    ax.set_ylabel('Count', fontsize=12)
    ax.set_title('Category Performance Comparison', fontsize=14, fontweight='bold')
    ax.set_xticks(x)
    ax.set_xticklabels(df_cat['category'])
    ax.legend()
    plt.tight_layout()
    plt.savefig(f'{output_dir}/category_performance.png', dpi=300, bbox_inches='tight')
    plt.close()
    
    # 2. Engagement distribution
    df_dist = dashboard.execute_query("""
        SELECT total_engagements
        FROM engagement_summary
        WHERE publish_date >= CURRENT_DATE - INTERVAL '30 days'
          AND total_engagements > 0
    """)
    
    fig, ax = plt.subplots(figsize=(12, 6))
    ax.hist(df_dist['total_engagements'], bins=50, color='#9b59b6', alpha=0.7, edgecolor='black')
    ax.set_xlabel('Total Engagements', fontsize=12)
    ax.set_ylabel('Frequency', fontsize=12)
    ax.set_title('Engagement Distribution (Last 30 Days)', fontsize=14, fontweight='bold')
    ax.axvline(df_dist['total_engagements'].median(), color='red', linestyle='--', 
               linewidth=2, label=f'Median: {df_dist["total_engagements"].median():.0f}')
    ax.legend()
    plt.tight_layout()
    plt.savefig(f'{output_dir}/engagement_distribution.png', dpi=300, bbox_inches='tight')
    plt.close()
    
    print(f"Static visualizations saved to {output_dir}/")


# ========================================
# Main Execution
# ========================================

if __name__ == "__main__":
    # Initialize dashboard
    dashboard = EngagementDashboard(DB_CONFIG)
    
    # Generate interactive HTML dashboard
    dashboard.generate_html_dashboard('jumper_media_dashboard.html')
    
    # Generate static visualizations
    create_static_visualizations(DB_CONFIG)
    
    # Print summary statistics
    print("\n" + "="*60)
    print("DASHBOARD SUMMARY")
    print("="*60)
    
    summary_query = """
    SELECT 
        COUNT(DISTINCT post_id) as total_posts,
        COUNT(DISTINCT author_id) as total_authors,
        SUM(total_engagements) as total_engagements,
        AVG(total_engagements) as avg_engagements_per_post,
        MAX(total_engagements) as max_engagements
    FROM engagement_summary
    WHERE publish_date >= CURRENT_DATE - INTERVAL '30 days'
    """
    
    summary = dashboard.execute_query(summary_query)
    print(f"\nLast 30 Days Performance:")
    print(f"  Total Posts: {summary['total_posts'].iloc[0]:,}")
    print(f"  Active Authors: {summary['total_authors'].iloc[0]:,}")
    print(f"  Total Engagements: {summary['total_engagements'].iloc[0]:,}")
    print(f"  Avg Engagements/Post: {summary['avg_engagements_per_post'].iloc[0]:.2f}")
    print(f"  Best Performing Post: {summary['max_engagements'].iloc[0]:,} engagements")
    print("\n" + "="*60)
    
    print("\n✅ All visualizations generated successfully!")
    print("📊 Open 'jumper_media_dashboard.html' in your browser to view the interactive dashboard")