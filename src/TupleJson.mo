import Array "mo:core/Array";
import Json "Json";

module {

  /// Encodes a tuple of any arity from two upwards as an array, JSON having
  /// nothing closer to a tuple.
  public func encodeJson(__tuple : [() -> Json.Json]) : Json.Json {
    #Array(__tuple.map(func(encode) = encode()))
  };

};
