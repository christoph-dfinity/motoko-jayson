import Json "Json";

module {

  /// Encodes `()` as null, which is what a variant case written without a
  /// payload needs: `#red` is `#red : ()`.
  public func encodeJson(_self : ()) : Json.Json {
    #Null
  };

};
