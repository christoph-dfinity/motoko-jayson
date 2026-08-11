import CoreArray "mo:core/Array";
import CoreInt "mo:core/Int";
import List "mo:core/List";
import CoreText "mo:core/Text";
import Json "Json";
import { type List; type Order } "mo:core/Types";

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
    CoreText.compare(f1.0, f2.0)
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

  public module Text {
    public func encodeJson(self : Text) : Json {
      #String(self)
    };

    public func decodeJson(json : Json) : ?Text {
      let #String(text) = json else return null;
      ?text
    };
  };

  public module Bool {
    public func encodeJson(self : Bool) : Json {
      #Bool(self)
    };

    public func decodeJson(json : Json) : ?Bool {
      let #Bool(bool) = json else return null;
      ?bool
    };
  };

  public module Nat {
    public func decodeJson(json : Json) : ?Nat {
      let #Number(#Int(int)) = json else return null;
      if (int < 0) return null;
      ?CoreInt.abs(int)
    };
  };

  public module Int {
    public func encodeJson(self : Int) : Json {
      #Number(#Int(self))
    };

    public func decodeJson(json : Json) : ?Int {
      let #Number(#Int(int)) = json else return null;
      ?int
    };
  };

  public module Float {
    /// A non-finite float has no JSON representation, and `toJson` renders it as
    /// `inf`, `-inf` or `NaN`, none of which parse back — see `Json.stringify`.
    public func encodeJson(self : Float) : Json {
      #Number(#Float(self))
    };

    /// An integer lexeme decodes too: `1` and `1.0` denote the same JSON number,
    /// and only the parsed form keeps them apart.
    public func decodeJson(json : Json) : ?Float {
      let #Number(number) = json else return null;
      ?number.toFloat()
    };
  };

  public module Option {
    public func encodeJson<T>(self : ?T, encodeJson : (implicit : T -> Json)) : Json {
      switch self {
        case null { #Null };
        case (?t) { encodeJson(t) };
      }
    };

    public func decodeJson<T>(json : Json, decodeJson : (implicit : Json -> ?T)) : ??T = do? {
      if (json == #Null) return ?null;
      ?(decodeJson(json)!)
    };
  };

  public module Array {
    public func decodeJson<T>(json : Json, decodeJson : (implicit : Json -> ?T)) : ?[T] = do? {
      let #Array(elements) = json else return null;
      let res = List.empty<T>();
      for (element in elements.values()) {
        res.add(decodeJson(element)!);
      };
      res.toArray()
    };

    public func encodeJson<T>(self : [T], encodeJson : (implicit : T -> Json)) : Json {
      #Array(self.map<T, Json>(encodeJson))
    };
  };

};
