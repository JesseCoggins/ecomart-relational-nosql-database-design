const retail = db.getSiblingDB("ecomart");

// Business question: Which grocery members have the most recorded item purchases?
// 1. Member activity: count item records, not distinct shopping visits
printjson(retail.groceries.aggregate([
  { $group: { _id: "$Member_number", recordedItemCount: { $sum: 1 } } },
  { $sort: { recordedItemCount: -1, _id: 1 } },
  { $limit: 10 }
]).toArray());

// Business question: Which high-ranked cosmetics are suitable for combination skin?
// 2. High-ranked cosmetics suitable for combination skin
printjson(retail.cosmetics.find({ Combination: 1 }, { _id: 0, Name: 1, Brand: 1, Rank: 1 })
  .sort({ Rank: -1, Name: 1 })
  .limit(10).toArray());

// Business question: Which ingredient lists include the text "Butylene Glycol", ordered by rating?
// 3. Case-insensitive text match, including longer ingredient names
{
  const filter = {
    Ingredients: { $regex: "Butylene Glycol", $options: "i" }
  };
  const matches = retail.cosmetics.find(filter, { _id: 0, Name: 1, Brand: 1, Rank: 1 })
    .sort({ Rank: -1, Name: 1 });
  printjson({ count: retail.cosmetics.countDocuments(filter), firstTen: matches.limit(10).toArray() });
}
