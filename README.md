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
