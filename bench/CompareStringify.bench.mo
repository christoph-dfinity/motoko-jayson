import Array "mo:core/Array";
import Bench "mo:bench-helper";
import Compare "Compare";
import Json "../src/Json";
import Runtime "mo:core/Runtime";
import Serde "mo:serde";
import { JSON } "mo:serde";

module {

  public func init() : Bench.V1 {
    let schema : Bench.Schema = {
      name = "Json.stringify vs serde";
      description = "The library's own generic value back to text: `Json.stringify` against `serde`'s `JSON.fromCandid`. Each side renders the value its own parser produced from the same document, so the pair mirrors `Json.parse vs serde`. Two of the rows are not like for like, because `serde` renders less than it was handed. Every float goes through `Float.format(#fix(2))`, so `0.001` and `1e-78` both come out as `0.00`, where this library emits the shortest text that reads back as the same double — finding it is what the floats row costs, and it is the one row `serde` wins. Strings are not escaped on the way out either, so a string holding a backslash or a control character comes back out as a different value, and in the control-character case as invalid JSON. `serde` also pads its output with spaces and orders record fields by Candid field hash rather than lexicographically, so it writes somewhat more bytes than the byte counts here would suggest for this library.";
      rows = Compare.kinds;
      cols = Compare.cols();
    };

    let documents = Compare.documents();

    // Parsed up front by each library's own parser: only the rendering should be
    // measured.
    let values = Array.map<[Text], [Json.Json]>(
      documents,
      func bySize = Array.map<Text, Json.Json>(
        bySize,
        func document {
          let ?value = Json.parse(document) else Runtime.trap("benchmark document does not parse");
          value
        }
      )
    );

    let candids = Array.map<[Text], [Serde.Candid]>(
      documents,
      func bySize = Array.map<Text, Serde.Candid>(
        bySize,
        func document {
          let #ok(candid) = JSON.toCandid(document) else Runtime.trap("benchmark document does not parse under serde");
          candid
        }
      )
    );

    Bench.V1(
      schema,
      func(kind, col) {
        let size = Compare.size(col);
        switch (Compare.libraries[Compare.library(col)]) {
          case "jayson" ignore Json.stringify(values[kind][size]);
          case "serde" ignore JSON.fromCandid(candids[kind][size]);
          case library Runtime.trap("unknown library " # library);
        }
      }
    )
  };

};
