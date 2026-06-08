import CoreInt "mo:core/Int";
import CoreNat "mo:core/Nat";
import CoreFloat "mo:core/Float";
import Iter "mo:core/Iter";
import List "mo:core/List";
import CoreText "mo:core/Text";
import { type List; type Iter; type Order } "mo:core/Types";

module {

  public func toJson<T>(self : T, encodeJson : (implicit : T -> Text)) : Text {
    encodeJson(self)
  };

  public type RecordBuilder = { fields : List<(Text, Text)> };

  public func encodeRecord() : RecordBuilder {
    { fields = List.empty() }
  };

  public func field<T>(self : RecordBuilder, name : Text, value : T, encodeJson : (implicit : T -> Text)) : RecordBuilder {
    self.fields.add((name, encodeJson(value)));
    self
  };

  /// Like `field` for optional values, but skips null fields instead of encoding literal `null`.
  public func optField<T>(self : RecordBuilder, name : Text, value : ?T, encodeJson : (implicit : T -> Text)) : RecordBuilder {
    let ?v = value else return self;
    self.fields.add((name, encodeJson(v)));
    self
  };

  public func build(self : RecordBuilder) : Text {
    var first = true;
    var result = "{";
    for ((lbl, value) in self.fields.values()) {
      if (not first) {
        result #= ",";
      };
      first := false;
      result #= "\"";
      result #= lbl;
      result #= "\":";
      result #= value;
    };
    result #= "}";
    result
  };

  public type Fields = List<(Text, Text)>;

  func compareField(f1 : (Text, Text), f2 : (Text, Text)) : Order {
    CoreText.compare(f1.0, f2.0)
  };

  public func decodeRecord(json : Text) : ?Fields = do? {
    let inner : Text = json
      .stripStart(#char('{'))!
      .stripEnd(#char('}'))!;
    // TODO json parsing
    let fields = List.empty<(Text, Text)>();
    for (kv in inner.split(#char(','))) {
      let ts = kv.split(#char(':'));
      let k = ts.next()!;
      let v = ts.next()!;
      if (ts.next() != null) return null;
      fields.add((k.stripStart(#char('\"'))!.stripEnd(#char('\"'))!, v))
    };
    fields.sortInPlace(compareField);
    fields
  };

  public func decodeField<T>(self : Fields, name : Text, decodeJson : (implicit : Text -> ?T)) : ?T {
    let #found(ix) = self.binarySearch(compareField, (name, "")) else return null;
    decodeJson(self.at(ix).1)
  };

  public func decodeOptField<T>(self : Fields, name : Text, decodeJson : (implicit : Text -> ?T)) : ??T = do? {
    let #found(ix) = self.binarySearch(compareField, (name, "")) else return ?null;
    ?decodeJson(self.at(ix).1)!
  };

  public func fromJson<T>(json : Text, decodeJson : (implicit : Text -> ?T)) : ?T {
    decodeJson(json)
  };

  public module Text {
    public func encodeJson(self : Text) : Text {
      // TODO: Escape
      "\"" # self # "\""
    };

    public func decodeJson(json : Text) : ?Text = do? {
      json
        .stripStart(#char('\"'))!
        .stripEnd(#char('\"'))!
    };
  };

  public module Nat {
    public func decodeJson(json : Text) : ?Nat {
      CoreNat.fromText(json)
    };
  };

  public module Int {
    public func encodeJson(self : Int) : Text {
      self.toText()
    };

    public func decodeJson(json : Text) : ?Int {
      CoreInt.fromText(json)
    };
  };

  public module Float {
    public func encodeJson(self : Float) : Text {
      self.toText()
    };

    // TODO
    // public func decodeJson(json : Text) : ?Float {
    //   CoreFloat.fromText(json)
    // };
  };

  public module Option {
    public func encodeJson<T>(self : ?T, encodeJson : (implicit : T -> Text)) : Text {
      switch self {
        case null { "null" };
        case (?t) { encodeJson(t) };
      }
    };

    public func decodeJson<T>(json : Text, decodeJson : (implicit : Text -> ?T)) : ??T = do? {
      if (json == "null") return ?null;
      ?(decodeJson(json)!)
    };
  };

  public module Array {
    public func decodeJson<T>(json : Text, decodeJson : (implicit : Text -> ?T)) : ?[T] = do? {
      let inner : Text = json
        .stripStart(#char('['))!
        .stripEnd(#char(']'))!;
      let res = List.empty<T>();
      for (val in inner.split(#char(','))) {
        res.add(decodeJson(val)!);
      };
      res.toArray()
    };

    public func encodeJson<T>(self : [T], encodeJson : (implicit : T -> Text)) : Text {
      if (self.size() == 0) {
        return "[]"
      };
      var result = "[";
      result #= encodeJson(self[0]);
      for (elem in self.values().drop(1)) {
        result #= ",";
        result #= encodeJson(elem);
      };
      result #= "]";
      result
    };
  };

};
