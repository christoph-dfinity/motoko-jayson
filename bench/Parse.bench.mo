import Bench "mo:bench-helper";
import Documents "Documents";
import Json "../src/Json";

module {

  public func init() : Bench.V1 {
    let schema : Bench.Schema = {
      name = "Json.parse";
      description = "Parsing arrays of 100/1000/10000 values, by value type. Numbers with a fraction go through an exact big-integer conversion to a double, so they cost considerably more than the rest.";
      rows = Documents.kinds;
      cols = Documents.sizes;
    };

    // Built up front: only the parse itself should be measured.
    let documents = Documents.all();

    Bench.V1(
      schema,
      func(kind, size) {
        ignore Json.parse(documents[kind][size])
      }
    )
  };

};
