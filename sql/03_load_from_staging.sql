-- Run in a single transaction using psql --single-transaction.
\set ON_ERROR_STOP on
-- The source CSV has month/day/year dates, including 10/23/2014.
SET LOCAL DateStyle TO 'ISO, MDY';

-- Raw-load staging table
CREATE TABLE StagingTable (
    Region VARCHAR(100),
    Country VARCHAR(100),
    ItemType VARCHAR(100),
    SalesChannel VARCHAR(50),
    OrderPriority VARCHAR(10),
    OrderDate DATE,
    OrderID INT PRIMARY KEY NOT NULL,
    ShipDate DATE,
    UnitsSold INT,
    UnitPrice NUMERIC(10, 2),
    UnitCost NUMERIC(10, 2),
    TotalRevenue NUMERIC(15, 2),
    TotalCost NUMERIC(15, 2),
    TotalProfit NUMERIC(15, 2)
);

-- Run this script from the repository root so the relative path below resolves correctly.
\copy public.stagingtable FROM 'data/Sales_Records.csv' WITH (FORMAT csv, HEADER true)

-- The distributed file contains 100,000 orders. Set expected_rows explicitly
-- when using a different-sized fixture. The primary key rejects duplicate IDs.
\if :{?expected_rows}
\else
  \set expected_rows 100000
\endif
SELECT set_config('ecomart.expected_rows', :'expected_rows', true);
DO $$
BEGIN
    IF current_setting('ecomart.expected_rows')::integer < 1
       OR (SELECT COUNT(*) FROM StagingTable) <> current_setting('ecomart.expected_rows')::integer THEN
        RAISE EXCEPTION 'Unexpected order count. Check the input file and expected_rows.';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM Orders) OR EXISTS (SELECT 1 FROM Region)
       OR EXISTS (SELECT 1 FROM Country) OR EXISTS (SELECT 1 FROM ItemType)
       OR EXISTS (SELECT 1 FROM SalesChannel) THEN
        RAISE EXCEPTION 'This initial load needs empty destination tables';
    END IF;
END $$;

-- Reject empty categories and reconcile the source amounts before loading.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM StagingTable
        WHERE NULLIF(BTRIM(Region), '') IS NULL
           OR NULLIF(BTRIM(Country), '') IS NULL
           OR NULLIF(BTRIM(ItemType), '') IS NULL
           OR NULLIF(BTRIM(SalesChannel), '') IS NULL
           OR NULLIF(BTRIM(OrderPriority), '') IS NULL
    ) THEN
        RAISE EXCEPTION 'Missing or blank sales category';
    END IF;
    IF EXISTS (
        SELECT 1 FROM StagingTable
        WHERE TotalRevenue IS DISTINCT FROM UnitsSold * UnitPrice
           OR TotalCost IS DISTINCT FROM UnitsSold * UnitCost
           OR TotalProfit IS DISTINCT FROM UnitsSold * (UnitPrice - UnitCost)
    ) THEN
        RAISE EXCEPTION 'Source totals disagree with units, price or cost';
    END IF;
END $$;

-- Load normalized dimensions
INSERT INTO Region (RegionName)
SELECT DISTINCT Region
FROM StagingTable
WHERE Region IS NOT NULL;

INSERT INTO Country (CountryName, RegionID)
SELECT DISTINCT st.Country, r.RegionID
FROM StagingTable st
JOIN Region r ON st.Region = r.RegionName
WHERE st.Country IS NOT NULL;

INSERT INTO ItemType (ItemType)
SELECT DISTINCT ItemType
FROM StagingTable
WHERE ItemType IS NOT NULL;

INSERT INTO SalesChannel (SalesChannel)
SELECT DISTINCT SalesChannel
FROM StagingTable
WHERE SalesChannel IS NOT NULL;

-- Load fact table
INSERT INTO Orders (
    OrderID,
    CountryID,
    ItemTypeID,
    SalesChannelID,
    OrderPriority,
    OrderDate,
    ShipDate,
    UnitsSold,
    UnitPrice,
    UnitCost
)
SELECT
    st.OrderID,
    c.CountryID,
    it.ItemTypeID,
    sc.SalesChannelID,
    st.OrderPriority,
    st.OrderDate,
    st.ShipDate,
    st.UnitsSold,
    st.UnitPrice,
    st.UnitCost
FROM StagingTable st
JOIN Region r ON st.Region = r.RegionName
JOIN Country c ON st.Country = c.CountryName AND c.RegionID = r.RegionID
JOIN ItemType it ON st.ItemType = it.ItemType
JOIN SalesChannel sc ON st.SalesChannel = sc.SalesChannel;

-- A missing dimension key must never silently remove an order.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM Orders) <> (SELECT COUNT(*) FROM StagingTable) THEN
        RAISE EXCEPTION 'Some staged orders did not load';
    END IF;
END $$;
DROP TABLE StagingTable;
