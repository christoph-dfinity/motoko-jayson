import Bench "mo:bench-helper";
import Compare "Compare";
import Json "../src/Json";
import Runtime "mo:core/Runtime";
import { JSON } "mo:serde";

module {

  public func init() : Bench.V1 {
    let schema : Bench.Schema = {
      name = "Json.parse vs serde";
      description = "Text to the library's own generic value: `Json.parse` against `serde`'s `JSON.toCandid`, which parses and then rewrites the result as the `Candid` variant `serde` decodes from. Both are the entry point you reach for when the document's shape is not known at compile time. The corpus is the one `Json.parse` uses, minus what `serde` cannot do at all: the sizes stop at 1000 because `serde` recurses once per character of the input, so the 10000-value documents exhaust the stack rather than merely costing more, and the `escapes` kind is left out because `serde` has no support for `\\uXXXX` and rejects any document containing one.";
      rows = Compare.kinds;
      cols = Compare.cols();
    };

    // Built up front: only the parse itself should be measured.
    let documents = Compare.documents();

    Bench.V1(
      schema,
      func(kind, col) {
        let document = documents[kind][Compare.size(col)];
        switch (Compare.libraries[Compare.library(col)]) {
          case "jayson" ignore Json.parse(document);
          case "serde" ignore JSON.toCandid(document);
          case library Runtime.trap("unknown library " # library);
        }
      }
    )
  };

};
