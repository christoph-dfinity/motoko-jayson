// `Array` is what makes the contextual-dot calls `fields.sort(…)` and
// `self.binarySearch(…)` below resolve, so it is used despite never being
// mentioned by name.
import Array "mo:core/Array";
import List "mo:core/List";
import Text "mo:core/Text";
import Json "Json";
import { type List; type Order } "mo:core/Types";

/// The generic half of the library: the entry points that take an implicit
/// encoder or decoder, and the record builder they are usually driven from.
///
/// The instances themselves live one per file — `TextJson`, `BoolJson`,
/// `NatJson`, `IntJson`, `FloatJson`, `OptionJson`, `ArrayJson` — because
/// implicit resolution only sees the direct fields of a module in scope, so an
/// instance nested inside this module would never be found. Import the ones you
/// use; there is no aggregator, as a module can hold only one field named
/// `encodeJson`.
module {

  public type Json = Json.Json;

  /// Render `self` as a JSON document: the mirror of `fromJson`.
  public func toJson<T>(self : T, encodeJson : (implicit : T -> Json)) : Text {
    encodeJson(self).stringify()
  };

  public type RecordBuilder = { fields : List<(Text, Json)> };

  public func encodeRecord() : RecordBuilder {
    { fields = List.empty() }
  };

  public func field<T>(self : RecordBuilder, name : Text, value : T, encodeJson : (implicit : T -> Json)) : RecordBuilder {
    self.fields.add((name, encodeJson(value)));
    self
  };

  /// Like `field` for optional values, but skips null fields instead of encoding literal `null`.
  public func optField<T>(self : RecordBuilder, name : Text, value : ?T, encodeJson : (implicit : T -> Json)) : RecordBuilder {
    let ?v = value else return self;
    self.fields.add((name, encodeJson(v)));
    self
  };

  /// Fields keep the order they were added in, which `#Object` preserves.
  public func build(self : RecordBuilder) : Json {
    #Object(self.fields.toArray())
  };

  /// The fields of an object, sorted by name so that `decodeField` can find one
  /// without a linear scan.
  public type Fields = [(Text, Json)];

  func compareField(f1 : (Text, Json), f2 : (Text, Json)) : Order {
    Text.compare(f1.0, f2.0)
  };

  public func decodeRecord(json : Json) : ?Fields {
    let #Object(fields) = json else return null;
    ?fields.sort(compareField)
  };

  public func decodeField<T>(self : Fields, name : Text, decodeJson : (implicit : Json -> ?T)) : ?T {
    let #found(ix) = self.binarySearch(compareField, (name, #Null)) else return null;
    decodeJson(self[ix].1)
  };

  /// The counterpart of `optField`: a missing field decodes to `null` rather than
  /// failing. So does a field present as literal `null`, which `optField` never
  /// writes but another encoder may.
  public func decodeOptField<T>(self : Fields, name : Text, decodeJson : (implicit : Json -> ?T)) : ??T = do? {
    let #found(ix) = self.binarySearch(compareField, (name, #Null)) else return ?null;
    let value = self[ix].1;
    if (value == #Null) return ?null;
    ?decodeJson(value)!
  };

  public func fromJson<T>(json : Text, decodeJson : (implicit : Json -> ?T)) : ?T = do? {
    decodeJson(Json.parse(json)!)!
  };

};
