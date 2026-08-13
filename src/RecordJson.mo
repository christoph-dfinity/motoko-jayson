// `Array` is what makes the contextual-dot call `__record.map(…)` resolve, so it
// is used despite never being mentioned by name.
import Array "mo:core/Array";
import Json "Json";

module {

  /// Encodes any record whose field types have encoders of their own: the
  /// compiler decomposes the record and calls this with a thunk per field.
  /// Fields come out in Motoko's order for them, which is lexicographic.
  ///
  /// A `null` field is written out rather than dropped, since `optField` on
  /// `encodeRecord` is the only way to omit one — a record that wants that keeps
  /// a hand-written `encodeJson`. Decoding does not derive at all, so
  /// `decodeJson` is hand-written either way.
  public func encodeJson(__record : [(Text, () -> Json.Json)]) : Json.Json {
    #Object(__record.map(func((name, encode)) = (name, encode())))
  };

};
