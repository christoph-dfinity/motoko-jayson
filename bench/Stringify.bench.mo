import Array "mo:core/Array";
import Bench "mo:bench-helper";
import Documents "Documents";
import Json "../src/Json";
import Runtime "mo:core/Runtime";

module {

  public func init() : Bench.V1 {
    let schema : Bench.Schema = {
      name = "Json.stringify";
      description = "Rendering the parsed form of the same documents `Json.parse` is benchmarked on. Floats are the expensive row here too: each one is rendered at the shortest precision that still reads back as the same double, which is found by reparsing candidates.";
      rows = Documents.kinds;
      cols = Documents.sizes;
    };

    // Parsed up front: only the rendering should be measured.
    let values = Array.map<[Text], [Json.Json]>(
      Documents.all(),
      func bySize = Array.map<Text, Json.Json>(
        bySize,
        func document {
          let ?value = Json.parse(document) else Runtime.trap("benchmark document does not parse");
          value
        }
      )
    );

    Bench.V1(
      schema,
      func(kind, size) {
        ignore Json.stringify(values[kind][size])
      }
    )
  };

};
