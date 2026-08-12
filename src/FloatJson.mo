import Json "Json";

module {

  /// A non-finite float has no JSON representation, and `toJson` renders it as
  /// `inf`, `-inf` or `NaN`, none of which parse back — see `Json.stringify`.
  public func encodeJson(self : Float) : Json.Json {
    #Number(#Float(self))
  };

  /// An integer lexeme decodes too: `1` and `1.0` denote the same JSON number,
  /// and only the parsed form keeps them apart.
  public func decodeJson(json : Json.Json) : ?Float {
    let #Number(number) = json else return null;
    ?number.toFloat()
  };

};
