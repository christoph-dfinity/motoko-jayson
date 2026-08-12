import Int "mo:core/Int";
import Json "Json";

module {

  /// `IntJson.encodeJson` covers `Nat` too, by function subtyping, but only for a
  /// caller who imports `IntJson` — an import naming a type they never wrote.
  /// With both in scope the compiler picks this one, as the more specific
  /// candidate.
  public func encodeJson(self : Nat) : Json.Json {
    #Number(#Int(self))
  };

  public func decodeJson(json : Json.Json) : ?Nat {
    let #Number(#Int(int)) = json else return null;
    if (int < 0) return null;
    ?Int.abs(int)
  };

};
