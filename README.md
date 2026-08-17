# motoko-jayson

JSON for Motoko, with the codecs passed as implicit arguments: `value.toJson()`
encodes anything for which an encoder is in scope, `Jayson.fromJson<T>(text)`
decodes anything for which a decoder is.

Requires moc 1.14.0 or newer.

## Install

```
mops add motoko-jayson
```

## Usage

Each type's codec lives in its own file — `TextJson`, `BoolJson`, `NatJson`,
`IntJson`, `FloatJson`, `OptionJson`, `ArrayJson` — and you import the ones you
use. `OptionJson` and `ArrayJson` take the element codec as an implicit argument
of their own, so they compose to any depth.

```motoko
import Jayson "mo:motoko-jayson";
import TextJson "mo:motoko-jayson/TextJson";
import NatJson "mo:motoko-jayson/NatJson";
import ArrayJson "mo:motoko-jayson/ArrayJson";

assert 2.toJson() == "2";
assert ["a", "b"].toJson() == "[\"a\",\"b\"]";
assert Jayson.fromJson<[Nat]>("[1, 2, 3]") == ?[1, 2, 3];
```

`RecordJson`, `VariantJson` and `UnitJson` encode structurally, so importing them
gets you an encoder for any record or variant whose parts already have one — no
declaration per type. Records come out with their fields in lexicographic order,
variants externally tagged.

Tuples are an instance per arity instead, `Tuple2Json` through `Tuple10Json`, so
they decode as well as encode — as an array of exactly that many elements.

```motoko
import RecordJson "mo:motoko-jayson/RecordJson";
import VariantJson "mo:motoko-jayson/VariantJson";

assert ({ name = "Rex"; age = 3 }).toJson() == "{\"age\":3,\"name\":\"Rex\"}";
assert (#circle(1.0) : { #circle : Float }).toJson() == "{\"circle\":1.0}";
```

Decoding does not derive, and neither does dropping a null field — a derived
encoder writes `null` where `optField` would omit the field. Both are reasons to
declare `encodeJson`/`decodeJson` in a module named after the type, which takes
precedence over derivation. No extra file is needed, and containers of the type
then work by derivation too:

```motoko
type User = { name : Text; nick : ?Text };

module User {
  public func encodeJson(self : User) : Jayson.Json {
    Jayson.encodeRecord()
      .field("name", self.name)
      .optField("nick", self.nick)   // omits the field entirely when null
      .build()
  };

  public func decodeJson(json : Jayson.Json) : ?User = do? {
    let fields = Jayson.decodeRecord(json)!;
    let name = fields.decodeField<Text>("name")!;
    let nick = fields.decodeOptField<Text>("nick")!;   // missing or null -> null
    { name; nick }
  };
};
```

`mo:motoko-jayson/Json` is the value type on its own, with no implicits
involved: `parse`, `stringify`, `quote`, and a `#Int`/`#Float` number split that
keeps whatever distinction the document made. Floats render in their shortest
round-tripping form, so `1e-78` survives a round trip.

## Development

```
mops test
mops bench
```

`mops bench` needs `[optimize]` in `mops.toml`: it makes mops run its own pinned
wasm-opt, which also stops it from falling back to the one bundled with dfx 0.30,
and that one cannot read the 64-bit tables moc 1.14 emits.

### Benchmarks against serde

`Parse.bench.mo` and `Stringify.bench.mo` measure this library on its own.
`CompareParse`, `CompareStringify` and `CompareTyped` put it next to
[`serde`](https://mops.one/serde) 3.5.0, the other JSON library on mops, on the
same documents — the first two at the generic-value level (`Json.parse` and
`Json.stringify` against `JSON.toCandid` and `JSON.fromCandid`), the third on the
whole way to and from a Motoko record, which is what both libraries are for.

Two things had to be worked around to get a comparison at all, and both are worth
knowing independently of the timings:

- `serde` parses by recursing once per character, so it exhausts the stack on
  documents this library handles. The comparison stops at 1000 values for that
  reason; the 10000-value documents the solo benchmarks use trap.
- `serde` has no support for `\uXXXX` escapes and rejects any document containing
  one, so the `escapes` kind is left out of the comparison.

Its serializer is also lossy where this one is not, which is why the floats row
of `CompareStringify` is the only cell `serde` wins: it renders every float as
`Float.format(#fix(2))`, so `0.001` and `1e-78` both come out `0.00`, and it does
not escape strings on the way out. Read that row as a different operation rather
than a faster one.

Two corpora are vendored into the test directory, since Motoko tests cannot read
files at runtime. Both generators take a path to an existing checkout, and
download the pinned revision themselves when given none.

`test/Conformance.test.mo` runs the [JSONTestSuite](https://github.com/nst/JSONTestSuite)
corpus vendored into `test/JsonTestSuite.mo`; regenerate it with
`scripts/gen-conformance.py`. It covers which documents are accepted and
rejected, and that parsing and rendering agree with each other.

`test/FloatConformance.test.mo` runs the
[parse_number_fxx](https://github.com/nigeltao/parse-number-fxx-test-data)
corpus vendored into `test/FloatTestSuite.mo`; regenerate it with
`scripts/gen-float-tests.py`. Its 16.5k number lexemes come with the double each
one denotes, so it covers what a document's numbers mean rather than only that
they survive — which agreement between parser and serializer cannot show.
