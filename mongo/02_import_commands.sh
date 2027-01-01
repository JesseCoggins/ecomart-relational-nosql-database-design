#!/usr/bin/env bash
# Initial load only. Run from the repository root with one writer.
set -euo pipefail

for file in data/cosmetics.json data/groceries.json; do
  if [[ ! -s "$file" ]]; then
    echo "Missing or empty file: $file" >&2
    exit 1
  fi
done

mongosh --quiet --norc --eval '
  // Parse both files first. A malformed second file must not leave a partial first load.
  const fs = require("fs");
  const present = x => typeof x === "string" && x.trim() !== "";
  function validDate(text) {
    if (!present(text) || !/^[0-9]{2}-[0-9]{2}-[0-9]{4}$/.test(text)) return false;
    const [day, month, year] = text.split("-").map(Number);
    const date = new Date(Date.UTC(year, month - 1, day));
    return date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 &&
      date.getUTCDate() === day;
  }
  function validate(name, count, valid) {
    const rows = JSON.parse(fs.readFileSync("data/" + name + ".json", "utf8"));
    if (!Array.isArray(rows) || rows.length !== count ||
        !rows.every(row => row && row._id === undefined && valid(row))) {
      throw Error("Unexpected " + name + " file. Check the supplied rows and required fields.");
    }
  }
  validate("cosmetics", 1472, row =>
    present(row.Name) && present(row.Brand) && present(row.Ingredients) &&
    Number.isFinite(row.Rank) && row.Rank >= 0 && row.Rank <= 5 && [0, 1].includes(row.Combination));
  validate("groceries", 38765, row =>
    Number.isInteger(row.Member_number) && validDate(row.Date) && present(row.itemDescription));
  const retail = db.getSiblingDB("ecomart");
  for (const name of ["cosmetics", "groceries"]) {
    if (!retail.getCollectionNames().includes(name)) {
      throw Error("Create both collections with 01_create_collections.js first.");
    }
    if (retail.getCollection(name).findOne({}, {_id: 1}) !== null) {
      throw Error("Initial load requires two empty collections. Existing data left intact.");
    }
  }'
for collection in cosmetics groceries; do
  mongoimport --db ecomart --collection "$collection" \
    --file "data/$collection.json" --jsonArray --stopOnError
done
mongosh --quiet --norc --eval '
  const retail = db.getSiblingDB("ecomart");
  const counts = {cosmetics: retail.cosmetics.countDocuments(), groceries: retail.groceries.countDocuments()};
  printjson(counts);
  if (counts.cosmetics !== 1472 || counts.groceries !== 38765) {
    throw Error("Counts differ from the supplied snapshot. Inspect this database before any further import.");
  }'
