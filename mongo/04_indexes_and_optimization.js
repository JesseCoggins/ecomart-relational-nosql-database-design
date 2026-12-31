const retail = db.getSiblingDB("ecomart");

// Member index experiment. Grouping all purchases still requires reading all item records.
retail.groceries.createIndex({ Member_number: 1 });

printjson(retail.groceries.aggregate([
  { $group: { _id: "$Member_number", recordedItemCount: { $sum: 1 } } },
  { $sort: { recordedItemCount: -1, _id: 1 } },
  { $limit: 10 }
]).toArray());

// Cover the sort keys including the name tie-break added in this adaptation.
retail.cosmetics.createIndex({ Combination: 1, Rank: -1, Name: 1 });

printjson(retail.cosmetics.find({ Combination: 1 }, { _id: 0, Name: 1, Brand: 1, Rank: 1 })
  .sort({ Rank: -1, Name: 1 })
  .limit(10).toArray());

// Query 3: preserve the original ingredient query's full result set.
// This unanchored substring search can still require scanning ingredient text.
// Adding a rating condition changes the business question; it is not an
// equivalent-query optimization.
{
  const filter = {
    Ingredients: { $regex: "Butylene Glycol", $options: "i" }
  };
  const matches = retail.cosmetics.find(filter, { _id: 0, Name: 1, Brand: 1, Rank: 1 })
    .sort({ Rank: -1, Name: 1 });
  printjson({ count: retail.cosmetics.countDocuments(filter), firstTen: matches.limit(10).toArray() });
}

// Separate business variant: retain only products rated at least 4.
// The full ingredient search returns 772 products; this variant returns 574.
{
  const filter = {
    Rank: { $gte: 4 },
    Ingredients: { $regex: "Butylene Glycol", $options: "i" }
  };
  const matches = retail.cosmetics.find(filter, { _id: 0, Name: 1, Brand: 1, Rank: 1 })
    .sort({ Rank: -1, Name: 1 });
  printjson({ count: retail.cosmetics.countDocuments(filter), firstTen: matches.limit(10).toArray() });
}
