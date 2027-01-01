# EcoMart retail reporting with PostgreSQL and MongoDB

I designed a five-table PostgreSQL database to turn **100,000 sales records** into consistent quarterly, regional and product reports. The regional report identifies Sub-Saharan Africa and Europe as the largest profit totals in the dataset. A separate MongoDB analysis explores member purchases and product attributes. Managers can use these reports to investigate regional performance and product mix.

[Review the PostgreSQL reporting queries](sql/04_queries.sql) · [See the timing comparison](#query-optimization) · [Explore the MongoDB queries](mongo/03_queries.js)

## Relational design

A staging table accepts the sales CSV. SQL then loads five normalized tables. Each order references a country, item type and sales channel, and each country belongs to a region. Storing those relationships once gives the three management reports a consistent definition of region and product. The views and queries use the same 2010–2024 date filter. Actual orders end July 28, 2017. The final quarter covers 28 days. [Schema](sql/02_schema.sql) · [Staging and load](sql/03_load_from_staging.sql) · [Reporting views](sql/07_views.sql)

![EcoMart entity-relationship diagram linking orders to country, item type and sales channel, and country to region](assets/relational-schema.png)

*The original course diagram labels the order key as serial. The adapted schema uses the imported integer ID as its primary key and enforces unique dimension keys.*

## Business reporting results

Applying the reporting queries’ 2010–2024 date filter to the included CSV retains all 100,000 orders, dated January 2010 through July 2017. Recomputing `UnitsSold × (UnitPrice − UnitCost)` gives:

| Region | Total modeled sales profit |
|---|---:|
| Sub-Saharan Africa | $10,306,312,642.23 |
| Europe | $10,080,579,491.05 |
| Asia | $5,707,511,516.76 |

These are the three largest regional totals in this scenario. Managers could use the seven-region report to prioritize investigation, then compare order volume and product mix before deciding where to invest. The totals are dataset aggregations, not profit improvements caused by the database. The other reports return 31 year-quarter groups and 12 product types.

## Query optimization

I compared pgAdmin completion times for three management reports before and after indexing. Both runs used the 100,000-order dataset. Each query returned the same number of rows in both runs.

| PostgreSQL report | Rows returned | Before indexing | After indexing |
|---|---:|---:|---:|
| Quarterly revenue and profit | 31 | 80 ms | 73 ms |
| Revenue and profit by region | 7 | 89 ms | 71 ms |
| Product performance by item type | 12 | 89 ms | 76 ms |

The regional report had the largest observed difference at 18 ms. I timed each query once before and once after indexing. Those runs show the observed difference, but I would need repeated runs under comparable conditions to claim a repeatable speedup. [Reporting queries](sql/04_queries.sql) · [Index definitions](sql/05_indexes.sql)

For the product report, I also explored aggregating orders by item type before joining the product names. The repository includes both a subquery and a common table expression for that approach. The MongoDB project separately covers indexes for member purchases and cosmetic product searches. [SQL aggregation examples](sql/06_optimization_examples.sql) · [MongoDB optimization examples](mongo/04_indexes_and_optimization.js)

## NoSQL project

The grocery query ranks members by recorded item purchases. Each document is an item row, so `recordedItemCount` does not count shopping visits. For example, member 3180 has 36 item rows across 10 recorded dates. Counting dates gives a different ranking. The file lacks a basket ID. Tied item counts are ordered by member number so the top ten are reproducible.

The cosmetics queries find highly rated products for combination skin and search ingredients for a marketing brief. A case-insensitive search for “Butylene Glycol” in the ingredient lists returns 772 products, ordered by rating and name. Two matches come from “Polybutylene Glycol,” so the count measures text matches. Its equivalent example preserves that result set. A separately labeled business variant requires `Rank >= 4` and returns 574 products. That filter changes the question. The cosmetics index includes skin type and rank, while an unanchored ingredient-substring search can still require scanning text. [Collection definitions](mongo/01_create_collections.js) · [Aggregation and search queries](mongo/03_queries.js)

## Run it yourself

These are portfolio adaptations of the two course databases. They share the name `ecomart` on separate database servers. The public scripts include load checks and deterministic tie-breaking. The timings above refer to the earlier report.

Use a fresh, isolated database for each initial load. From the repository root, create `ecomart`, then load its schema and sales records. Use a PostgreSQL role with database-creation privileges. The sales import runs in a single transaction and should leave exactly 100,000 orders.

~~~sh
psql -v ON_ERROR_STOP=1 -d postgres -f sql/01_create_database.sql
psql -v ON_ERROR_STOP=1 -d ecomart -f sql/02_schema.sql
psql -v ON_ERROR_STOP=1 --single-transaction -d ecomart -f sql/03_load_from_staging.sql
psql -d ecomart -c "SELECT count(*) FROM orders"
~~~

The load uses PostgreSQL 17 with psql in this reproduction. It checks the CSV header and field order, trims surrounding whitespace from category names, rejects shipment dates before order dates and checks amounts before rounding. Seven country names have trailing spaces in the supplied file. Trimming them keeps all 185 country names and the same report totals. The load checks for 100,000 distinct order IDs, rejects blank categories and compares the source totals with the amounts calculated from units, prices and costs. For a different fixture, pass `-v expected_rows=N` to the load command with the expected positive count.

For optional reports, run the following on a new database after loading. Repeat the first query script after creating the indexes to compare results. The views apply the same reporting dates.

~~~sh
psql -v ON_ERROR_STOP=1 -d ecomart -f sql/04_queries.sql
psql -v ON_ERROR_STOP=1 -d ecomart -f sql/05_indexes.sql
psql -v ON_ERROR_STOP=1 -d ecomart -f sql/06_optimization_examples.sql
psql -v ON_ERROR_STOP=1 -d ecomart -f sql/07_views.sql
~~~

For MongoDB, create the collections in the separate MongoDB database also named `ecomart`, then import both JSON arrays. The two databases are independent. Use a local test instance with no other writers. Before the first write, the MongoDB script parses both arrays, checks record counts, required query fields, calendar dates in DD-MM-YYYY format and the observed 0 to 5 rating range, and requires two empty collections. The two imports are separate. If an import fails partway through, inspect the failure and retry in a fresh database.

~~~sh
mongosh --file mongo/01_create_collections.js
bash mongo/02_import_commands.sh
mongosh --file mongo/03_queries.js
~~~

Run the commands from the repository root with `mongosh` and `mongoimport` on your path. Expect 1,472 cosmetics and 38,765 grocery item rows. The ingredient query prints the count and first ten ranked matches. The optional fourth script creates indexes and also prints the 574-product variant. [Index definitions](sql/05_indexes.sql) · [MongoDB import commands](mongo/02_import_commands.sh) · [Dataset notes](data/README.md)

## Data and environment

See the [source notes](data/README.md) for the WGU retail sales, groceries and cosmetics data. Use PostgreSQL with psql and MongoDB with mongosh and mongoimport as described above.

*WGU M.S. in Data Analytics coursework, D597 Data Management.*
