import sqlite3
import pandas as pd

print("="*70)
print("E-COMMERCE BUSINESS INTELLIGENCE ANALYSIS")
print("="*70)

# Connect to database
conn = sqlite3.connect('data/ecommerce.db')

# Read all SQL queries
with open('sql/business_analytics.sql', 'r') as f:
    sql_content = f.read()

# Split queries (simple split by SELECT)
queries = []
current_query = []
for line in sql_content.split('\n'):
    if line.strip().startswith('-- Query'):
        if current_query:
            queries.append('\n'.join(current_query))
        current_query = [line]
    elif current_query:
        current_query.append(line)

if current_query:
    queries.append('\n'.join(current_query))

print(f"\n📊 Found {len(queries)} SQL queries\n")

# Run first 5 queries as examples
for i, query_block in enumerate(queries[:5], 1):
    lines = query_block.split('\n')
    comment = lines[0].strip('-- ')
    
    # Extract actual SQL (skip comments)
    sql = '\n'.join([l for l in lines if not l.strip().startswith('--') and l.strip()])
    
    if 'SELECT' in sql.upper():
        try:
            print(f"\n{comment}")
            print("-" * 70)
            df = pd.read_sql_query(sql, conn)
            print(df.head(10))
            print()
        except Exception as e:
            print(f"Error: {e}\n")

conn.close()

print("\n" + "="*70)
print("✅ Analysis Complete! Check the results above.")
print("="*70)
