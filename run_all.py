"""
Runs every SQL file in ./sql on the CSV data with DuckDB and saves each result to ./results.

Run:
    pip install duckdb
    python generate_data.py
    python run_all.py
"""
import glob
import os

import duckdb

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
os.makedirs("results", exist_ok=True)

con = duckdb.connect()
con.execute(open("sql/00_schema.sql").read())

for path in sorted(glob.glob("sql/[0-9][0-9]_*.sql"))[1:]:
    name = os.path.splitext(os.path.basename(path))[0]
    df = con.execute(open(path).read()).df()
    df.to_csv(f"results/{name}.csv", index=False)
    print(f"\n=== {name} ({len(df)} rows)")
    print(df.to_string(index=False, max_rows=30))
