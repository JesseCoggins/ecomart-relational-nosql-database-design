# Additional checks

[Project overview](../README.md)

## Grocery counts

In the grocery data, each document is an item row, so `recordedItemCount` does not count shopping visits. For example, member 3180 has 36 item rows across 10 recorded dates. Counting dates gives a different ranking. The file lacks a basket ID. Tied item counts are ordered by member number so the top ten are reproducible.

## Ingredient search

The “Butylene Glycol” search returns 772 products, ordered by rating and name. Two matches come from “Polybutylene Glycol,” so the count measures text matches. The equivalent example in the optional script preserves that result set. A separately labeled business variant requires `Rank >= 4` and returns 574 products. That filter changes the question. The cosmetics index includes skin type and rank, while an unanchored ingredient-substring search can still require scanning text.

## PostgreSQL load

The load uses PostgreSQL 17 with psql in this reproduction. It checks the CSV header and field order, trims surrounding whitespace from category names, rejects shipment dates before order dates and checks amounts before rounding. Seven country names have trailing spaces in the supplied file. Trimming them keeps all 185 country names and the same report totals. The load checks for 100,000 distinct order IDs, rejects blank categories and compares the source totals with the amounts calculated from units, prices and costs. For a different fixture, pass `-v expected_rows=N` to the load command with the expected positive count.

## MongoDB load

The two databases are independent. Use a local test instance with no other writers. Before the first write, the MongoDB script parses both arrays, checks record counts, required query fields, calendar dates in DD-MM-YYYY format and the observed 0 to 5 rating range, and requires two empty collections. The two imports are separate. If an import fails partway through, inspect the failure and retry in a fresh database.
