import Json "Json";

module {

  public func encodeJson(self : Text) : Json.Json {
    #String(self)
  };

  public func decodeJson(json : Json.Json) : ?Text {
    let #String(text) = json else return null;
    ?text
  };

};
