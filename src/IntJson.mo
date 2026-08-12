import Json "Json";

module {

  public func encodeJson(self : Int) : Json.Json {
    #Number(#Int(self))
  };

  public func decodeJson(json : Json.Json) : ?Int {
    let #Number(#Int(int)) = json else return null;
    ?int
  };

};
