// @testmode wasi
import Json "../src/Json";
import Suite "JsonTestSuite";
import Debug "mo:core/Debug";
import List "mo:core/List";
import Nat "mo:core/Nat";

// JSON conformance: roundtripping.
//
// For every document in the JSONTestSuite corpus that a conforming parser must
// accept, we check that:
//
//   1. `parse` accepts it, and
//   2. rendering and reparsing is stable:
//
//        let ?v = parse(input);
//        parse(stringify(v)) == ?v
//
// `stringify(parse(input)) == input` is deliberately *not* required. Numbers are
// decoded to Int/Float, so `1.0e2` normalizes to `100`, and insignificant
// whitespace is dropped. Stability of that normalization is the property that
// actually pins down parser and serializer against each other: it fails if
// either one loses information the other preserves.
//
// The limit of the property is that it cannot see a parser that is wrong
// *consistently*: one decoding `7` as `8` still roundtrips. Catching that needs
// expected values, and catching bad documents needs the `n_*` corpus. Neither is
// covered yet.

let failures = List.empty<Text>();
var passed = 0;

func check(name : Text, input : Text) {
  func fail(reason : Text) {
    failures.add(name # ": " # reason)
  };

  let ?value = Json.parse(input) else return fail("rejected a valid document");

  let rendered = Json.stringify(value);
  let ?reparsed = Json.parse(rendered) else {
    return fail("stringify produced a document parse rejects: " # rendered)
  };

  if (reparsed != value) {
    return fail("roundtrip changed the value, via: " # rendered)
  };

  // Guards against a serializer that is non-deterministic rather than merely
  // normalizing, which the value comparison above would not catch.
  if (Json.stringify(reparsed) != rendered) {
    return fail("stringify is not a fixpoint: " # rendered # " vs " # Json.stringify(reparsed))
  };

  passed += 1;
};

for ((name, input) in Suite.accept.values()) {
  check(name, input);
};

Debug.print("roundtrip: " # passed.toText() # "/" # Suite.accept.size().toText() # " accepted documents");

// Rejection. Roundtripping alone says nothing about whether invalid documents
// are refused — a parser that accepted anything would still roundtrip — so the
// `n_*` corpus is what pins that side down.

var rejected = 0;

func checkRejected(name : Text, input : Text) {
  switch (Json.parse(input)) {
    case null rejected += 1;
    case (?value) {
      failures.add(name # ": accepted an invalid document as " # Json.stringify(value))
    };
  };
};

for ((name, input) in Suite.reject.values()) {
  checkRejected(name, input);
};

// Two `n_*` cases are too large to vendor as literals (see JsonTestSuite.mo), so
// their shapes are rebuilt here. Both probe what deep nesting does to a
// recursive-descent parser.
func repeat(fragment : Text, count : Nat) : Text {
  var result = "";
  var remaining = count;
  while (remaining > 0) {
    result #= fragment;
    remaining -= 1;
  };
  result
};

checkRejected("n_structure_100000_opening_arrays", repeat("[", 100000));
checkRejected("n_structure_open_array_object", repeat("[{\"\":", 50000));

let rejectTotal = Suite.reject.size() + 2;
Debug.print("rejection: " # rejected.toText() # "/" # rejectTotal.toText() # " invalid documents");
for (failure in failures.values()) {
  Debug.print("  FAIL " # failure);
};

assert failures.size() == 0;