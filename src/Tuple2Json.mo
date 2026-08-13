import Json "Json";

module {

  /// Encodes a 2-tuple as a two-element array. Every element's codec is an
  /// implicit argument of its own, so a tuple composes with the other instances
  /// to any depth.
  public func encodeJson<T1, T2>(
    self : (T1, T2),
    encode1 : (implicit : (encodeJson : T1 -> Json.Json)),
    encode2 : (implicit : (encodeJson : T2 -> Json.Json)),
  ) : Json.Json {
    #Array([encode1(self.0), encode2(self.1)])
  };

  /// An array of any other length is rejected rather than padded or truncated.
  public func decodeJson<T1, T2>(
    json : Json.Json,
    decode1 : (implicit : (decodeJson : Json.Json -> ?T1)),
    decode2 : (implicit : (decodeJson : Json.Json -> ?T2)),
  ) : ?(T1, T2) = do? {
    let #Array(elements) = json else return null;
    if (elements.size() != 2) return null;
    (decode1(elements[0])!, decode2(elements[1])!)
  };

};
