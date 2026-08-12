import Array "mo:core/Array";
import List "mo:core/List";
import Json "Json";

module {

  public func decodeJson<T>(json : Json.Json, decodeJson : (implicit : Json.Json -> ?T)) : ?[T] = do? {
    let #Array(elements) = json else return null;
    let res = List.empty<T>();
    for (element in elements.values()) {
      res.add(decodeJson(element)!);
    };
    res.toArray()
  };

  public func encodeJson<T>(self : [T], encodeJson : (implicit : T -> Json.Json)) : Json.Json {
    #Array(self.map<T, Json.Json>(encodeJson))
  };

};
