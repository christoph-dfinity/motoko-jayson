// @testmode wasi
import Json "../src/Json";
import Suite "FloatTestSuite";
import Debug "mo:core/Debug";
import Float "mo:core/Float";
import List "mo:core/List";
import Nat "mo:core/Nat";

// Float conformance: expected values, from the parse_number_fxx corpus.
//
// `Conformance.test.mo` checks that parsing and rendering agree with each other,
// and says where that stops: a parser that is wrong *consistently* still
// roundtrips, and `floatToText` searches for its shortest output by asking
// `parse` whether a candidate reads back — so a `parse` that is wrong the same
// way twice is invisible to it. Only an outside oracle can see that, and this is
// it. Every case here carries a value derived from the corpus's f64 bit pattern,
// reached without going through this library at all:
//
//   1. `parse` on the lexeme must produce that value, bit for bit, and
//   2. `stringify` on that value must produce the expected text — the shortest
//      representation that reads back, laid out as JavaScript lays it out.
//
// The second is the stronger of the two for the renderer: shortest-roundtripping
// output is unique, so anything but the exact expected text is either a digit too
// few (the value is lost), a digit too many (the output is not minimal), or the
// wrong layout.

let failures = List.empty<Text>();
var reported = 0;
var checked = 0;

// Only the first few failures are printed. A regression in `decimalToFloat`
// tends to take thousands of cases with it, and the first few localize it as
// well as all of them would.
let maxReported = 20;

func fail(message : Text) {
  reported += 1;
  if (reported <= maxReported) {
    failures.add(message)
  } else if (reported == maxReported + 1) {
    failures.add("... further failures not shown")
  };
};

// `==` on floats is IEEE equality: it holds between `0.0` and `-0.0`, which are
// different doubles and must render differently. Comparing the sign bit as well
// makes this the bit-for-bit comparison the corpus expects. No case is a NaN —
// JSON cannot spell one — so that gap in IEEE equality does not arise.
func identical(a : Float, b : Float) : Bool {
  a == b and Float.copySign(1.0, a) == Float.copySign(1.0, b)
};

// For diagnostics only, so a failure reads as a number rather than as a struct.
func show(value : Float) : Text {
  Json.stringify(#Number(#Float(value)))
};

for ((lexeme, expected, rendering) in Suite.cases.values()) {
  checked += 1;

  switch (Json.parse(lexeme)) {
    case (?#Number(number)) {
      let actual = Json.toFloat(number);
      // An integer lexeme decodes to `#Int`, and `Int` has no negative zero, so
      // `-0` arrives here as `0.0`. That is the one place where the sign of a
      // zero cannot survive the Int/Float split, and it is a property of the
      // split rather than of the conversion: `-0.0` keeps its sign. Everything
      // else has to match down to the bit.
      let sameValue = if (actual == 0.0 and number == #Int(0)) {
        expected == 0.0
      } else {
        identical(actual, expected)
      };
      // Both sides go through `show`, so a value that is a single bit out is
      // still visible as a difference rather than as two identical-looking
      // numbers.
      if (not sameValue) {
        fail("parse " # lexeme # ": got " # show(actual) # ", want " # show(expected))
      };
    };
    case (?other) fail("parse " # lexeme # ": got a non-number, " # Json.stringify(other));
    case null fail("parse " # lexeme # ": rejected a valid JSON number");
  };

  let printed = Json.stringify(#Number(#Float(expected)));
  if (printed != rendering) {
    fail("stringify of " # lexeme # ": got " # printed # ", want " # rendering)
  };
};

Debug.print("float values: " # checked.toText() # " lexeme(s) from the parse_number_fxx corpus");

// Overflow. JSON puts no bound on an exponent, so `1e999` is a valid document
// that has to come back as an infinity. Getting this wrong is not a rounding
// error but a wrapped or clamped value, which is why they are checked apart from
// the finite cases: `parseNumber` clamps the exponent it accumulates, and this is
// what says the clamp overflows the same way the unclamped exponent would.
let infinity = 1.0 / 0.0;
var overflowed = 0;

for ((lexeme, negative) in Suite.overflow.values()) {
  let want = if (negative) -infinity else infinity;
  switch (Json.parse(lexeme)) {
    case (?#Number(number)) {
      let actual = Json.toFloat(number);
      if (actual != want) {
        fail("parse " # lexeme # ": got " # show(actual) # ", want an infinity")
      } else {
        overflowed += 1
      };
    };
    case (?other) fail("parse " # lexeme # ": got a non-number, " # Json.stringify(other));
    case null fail("parse " # lexeme # ": rejected a valid JSON number");
  };
};

Debug.print("float overflow: " # overflowed.toText() # "/" # Suite.overflow.size().toText() # " lexeme(s) reached an infinity");

for (failure in failures.values()) {
  Debug.print("  FAIL " # failure);
};

assert reported == 0;
