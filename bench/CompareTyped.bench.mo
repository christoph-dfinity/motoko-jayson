import Array "mo:core/Array";
import ArrayJson "../src/ArrayJson";
import Bench "mo:bench-helper";
import BoolJson "../src/BoolJson";
import Compare "Compare";
import Documents "Documents";
import Jayson "../src/lib";
import NatJson "../src/NatJson";
import RecordJson "../src/RecordJson";
import Row "Row";
import Runtime "mo:core/Runtime";
import TextJson "../src/TextJson";
import { JSON } "mo:serde";

module {

  type Row = Row.Row;

  let directions = ["decode", "encode"];

  public func init() : Bench.V1 {
    let schema : Bench.Schema = {
      name = "typed vs serde";
      description = "The whole way between a JSON document and `[{ id : Nat; name : Text; ok : Bool }]`, which is what both libraries are actually for. This library goes through its `Json` value and the codec in scope: `Jayson.fromJson<[Row]>` and `rows.toJson()`. `serde` goes through a Candid blob instead, so a step of the path is the Candid serializer rather than either library: `JSON.fromText` then `from_candid`, and `to_candid` then `JSON.toText`, the latter also handed the record's field names so they survive as names instead of hashes. Both sides decode to the same value, and `Row` holds no float and needs no escape, so unlike the floats and strings rows of `Json.stringify vs serde` this is a like-for-like comparison throughout; the encoded text differs only in spacing and field order.";
      rows = directions;
      cols = Compare.cols();
    };

    // The `"objects"` documents are the ones shaped like `Row`.
    let objects = Array.map<Nat, Text>(Compare.sizes, func size = Documents.make("objects", size));

    // Decoded up front, so that the encode row measures only encoding.
    let values = Array.map<Text, [Row]>(
      objects,
      func document {
        let ?rows = Jayson.fromJson<[Row]>(document) else Runtime.trap("benchmark document does not decode");
        rows
      }
    );

    Bench.V1(
      schema,
      func(row, col) {
        let size = Compare.size(col);
        let library = Compare.libraries[Compare.library(col)];
        switch (directions[row], library) {
          case ("decode", "jayson") ignore Jayson.fromJson<[Row]>(objects[size]);
          case ("decode", "serde") {
            let #ok(blob) = JSON.fromText(objects[size], null) else Runtime.trap("serde failed to parse benchmark document");
            let decoded : ?[Row] = from_candid (blob);
            ignore decoded;
          };
          case ("encode", "jayson") ignore values[size].toJson();
          case ("encode", "serde") {
            let blob = to_candid (values[size]);
            ignore JSON.toText(blob, Row.keys, null);
          };
          case (direction, _) Runtime.trap("unknown cell " # direction # " " # library);
        }
      }
    )
  };

};
