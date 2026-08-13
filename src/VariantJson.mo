import Json "Json";

module {

  /// Encodes any variant whose payload types have encoders of their own,
  /// externally tagged: `#circle(1.0)` becomes `{"circle":1.0}`. A case written
  /// without a payload needs `UnitJson` in scope and renders as `{"red":null}`.
  ///
  /// The tag arrives already chosen — the compiler emits the `switch` — so an
  /// internally tagged shape, and decoding, stay hand-written.
  public func encodeJson(__variant : (Text, () -> Json.Json)) : Json.Json {
    let (tag, encodePayload) = __variant;
    #Object([(tag, encodePayload())])
  };

};
