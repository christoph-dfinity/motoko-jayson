import Json "Json";

module {

  /// Encodes a 10-tuple as a ten-element array. Every element's codec is an
  /// implicit argument of its own, so a tuple composes with the other instances
  /// to any depth.
  public func encodeJson<T1, T2, T3, T4, T5, T6, T7, T8, T9, T10>(
    self : (T1, T2, T3, T4, T5, T6, T7, T8, T9, T10),
    encode1 : (implicit : (encodeJson : T1 -> Json.Json)),
    encode2 : (implicit : (encodeJson : T2 -> Json.Json)),
    encode3 : (implicit : (encodeJson : T3 -> Json.Json)),
    encode4 : (implicit : (encodeJson : T4 -> Json.Json)),
    encode5 : (implicit : (encodeJson : T5 -> Json.Json)),
    encode6 : (implicit : (encodeJson : T6 -> Json.Json)),
    encode7 : (implicit : (encodeJson : T7 -> Json.Json)),
    encode8 : (implicit : (encodeJson : T8 -> Json.Json)),
    encode9 : (implicit : (encodeJson : T9 -> Json.Json)),
    encode10 : (implicit : (encodeJson : T10 -> Json.Json)),
  ) : Json.Json {
    #Array([encode1(self.0), encode2(self.1), encode3(self.2), encode4(self.3), encode5(self.4), encode6(self.5), encode7(self.6), encode8(self.7), encode9(self.8), encode10(self.9)])
  };

  /// An array of any other length is rejected rather than padded or truncated.
  public func decodeJson<T1, T2, T3, T4, T5, T6, T7, T8, T9, T10>(
    json : Json.Json,
    decode1 : (implicit : (decodeJson : Json.Json -> ?T1)),
    decode2 : (implicit : (decodeJson : Json.Json -> ?T2)),
    decode3 : (implicit : (decodeJson : Json.Json -> ?T3)),
    decode4 : (implicit : (decodeJson : Json.Json -> ?T4)),
    decode5 : (implicit : (decodeJson : Json.Json -> ?T5)),
    decode6 : (implicit : (decodeJson : Json.Json -> ?T6)),
    decode7 : (implicit : (decodeJson : Json.Json -> ?T7)),
    decode8 : (implicit : (decodeJson : Json.Json -> ?T8)),
    decode9 : (implicit : (decodeJson : Json.Json -> ?T9)),
    decode10 : (implicit : (decodeJson : Json.Json -> ?T10)),
  ) : ?(T1, T2, T3, T4, T5, T6, T7, T8, T9, T10) = do? {
    let #Array(elements) = json else return null;
    if (elements.size() != 10) return null;
    (decode1(elements[0])!, decode2(elements[1])!, decode3(elements[2])!, decode4(elements[3])!, decode5(elements[4])!, decode6(elements[5])!, decode7(elements[6])!, decode8(elements[7])!, decode9(elements[8])!, decode10(elements[9])!)
  };

};
