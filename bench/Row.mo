import Jayson "../src/lib";
import NatJson "../src/NatJson";
import TextJson "../src/TextJson";
import BoolJson "../src/BoolJson";

/// The record the typed comparison decodes to: the shape of the `"objects"`
/// documents in `Documents`.
///
/// `decodeJson` is written out because decoding does not derive, while encoding
/// is left to `RecordJson`, which is what a caller would actually do.
module Row {

  public type Row = { id : Nat; name : Text; ok : Bool };

  public func decodeJson(json : Jayson.Json) : ?Row = do? {
    let fields = Jayson.decodeRecord(json)!;
    {
      id = fields.decodeField<Nat>("id")!;
      name = fields.decodeField<Text>("name")!;
      ok = fields.decodeField<Bool>("ok")!;
    }
  };

  /// The field names `serde` needs handed to it to render a record with names
  /// rather than hashes.
  public let keys = ["id", "name", "ok"];

};
