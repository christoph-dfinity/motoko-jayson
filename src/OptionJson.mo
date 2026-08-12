import Json "Json";

module {

  public func encodeJson<T>(self : ?T, encodeJson : (implicit : T -> Json.Json)) : Json.Json {
    switch self {
      case null { #Null };
      case (?t) { encodeJson(t) };
    }
  };

  public func decodeJson<T>(json : Json.Json, decodeJson : (implicit : Json.Json -> ?T)) : ??T = do? {
    if (json == #Null) return ?null;
    ?(decodeJson(json)!)
  };

};
