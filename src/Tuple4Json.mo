import Json "Json";

module {

  /// Encodes a 4-tuple as a four-element array. Every element's codec is an
  /// implicit argument of its own, so a tuple composes with the other instances
  /// to any depth.
  public func encodeJson<T1, T2, T3, T4>(
    self : (T1, T2, T3, T4),
    encode1 : (implicit : (encodeJson : T1 -> Json.Json)),
    encode2 : (implicit : (encodeJson : T2 -> Json.Json)),
    encode3 : (implicit : (encodeJson : T3 -> Json.Json)),
    encode4 : (implicit : (encodeJson : T4 -> Json.Json)),
  ) : Json.Json {
    #Array([encode1(self.0), encode2(self.1), encode3(self.2), encode4(self.3)])
  };

  /// An array of any other length is rejected rather than padded or truncated.
  public func decodeJson<T1, T2, T3, T4>(
    json : Json.Json,
    decode1 : (implicit : (decodeJson : Json.Json -> ?T1)),
    decode2 : (implicit : (decodeJson : Json.Json -> ?T2)),
    decode3 : (implicit : (decodeJson : Json.Json -> ?T3)),
    decode4 : (implicit : (decodeJson : Json.Json -> ?T4)),
  ) : ?(T1, T2, T3, T4) = do? {
    let #Array(elements) = json else return null;
    if (elements.size() != 4) return null;
    (decode1(elements[0])!, decode2(elements[1])!, decode3(elements[2])!, decode4(elements[3])!)
  };

};
