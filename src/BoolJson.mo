import Json "Json";

module {

  public func encodeJson(self : Bool) : Json.Json {
    #Bool(self)
  };

  public func decodeJson(json : Json.Json) : ?Bool {
    let #Bool(bool) = json else return null;
    ?bool
  };

};
