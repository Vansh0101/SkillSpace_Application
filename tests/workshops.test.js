const test = require("node:test");
const assert = require("node:assert/strict");

const {
  workshops,
  remaining,
  filterWorkshops,
  reserve,
  cancel
} = require("../site/workshops.js");

test("six workshops and forty seats", () => {
  assert.equal(workshops.length, 6);
  assert.equal(
    workshops.reduce((s, w) => s + w.capacity, 0),
    40
  );
});

test("category and search combine", () => {
  assert.deepEqual(
    filterWorkshops(workshops, "Technology", "azure")
      .map(w => w.id),
    ["W101"]
  );
});

test("search is case insensitive", () => {
  assert.equal(
    filterWorkshops(workshops, "", "  DESIGN ").length,
    1
  );
});

test("reserve decreases available seat and prevents duplicate", () => {
  let r = reserve("W101", []);
  assert.equal(remaining(workshops[0], r), 11);
  assert.deepEqual(reserve("W101", r), r);
});

test("sold out and unknown cannot be reserved", () => {
  assert.deepEqual(reserve("W105", []), []);
  assert.deepEqual(reserve("unknown", []), []);
});

test("cancel restores seat", () => {
  assert.equal(
    remaining(
      workshops[0],
      cancel("W101", ["W101"])
    ),
    12
  );
});

test("V2 availability filter is off by default", () => {
  const items = filterWorkshops(workshops, "", "");
  assert.equal(items.length, 6);
  assert.ok(items.some(w => w.id === "W105"));
});

test("V2 availability filter hides sold-out workshops", () => {
  const items = filterWorkshops(workshops, "", "", true);
  assert.equal(items.length, 5);
  assert.ok(!items.some(w => w.id === "W105"));
});

test("V2 availability combines with category and search", () => {
  const items = filterWorkshops(
    workshops, "Technology", "azure", true
  );
  assert.deepEqual(items.map(w => w.id), ["W101"]);
});

test("V2 sold-out search returns no matches when enabled", () => {
  const items = filterWorkshops(
    workshops, "Career", "Portfolio", true
  );
  assert.deepEqual(items, []);
});

test("V2 availability respects current reservations", () => {
  const sample = [
    { id: "TEST", title: "Demo", category: "Technology", capacity: 1 }
  ];

  assert.equal(
    filterWorkshops(sample, "", "", true, []).length,
    1
  );

  assert.equal(
    filterWorkshops(sample, "", "", true, ["TEST"]).length,
    0
  );
});

test("Intentional CI failure demonstration", () => {
  assert.equal(1, 2);
});
