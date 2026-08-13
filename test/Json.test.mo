// @testmode wasi
import Json "../src/Json";

// Unit tests for the serializer half of the roundtrip property. The conformance
// suite in `Conformance.test.mo` can only exercise `stringify` once `parse`
// works, so pin its output down directly here.

// Literals
assert Json.stringify(#Null) == "null";
assert Json.stringify(#Bool(true)) == "true";
assert Json.stringify(#Bool(false)) == "false";

// Integers are arbitrary precision
assert Json.stringify(#Number(#Int(0))) == "0";
assert Json.stringify(#Number(#Int(-1))) == "-1";
assert Json.stringify(#Number(#Int(123456789012345678901234567890))) == "123456789012345678901234567890";

// Floats render as the shortest text that parses back to the same double. Every
// result carries a `.` or an `e` so that reparsing yields `#Float` and not
// `#Int`, and none carry the digit-group underscores of `Float.toText` or the
// fixed-point padding of `Float.format(#exact)`.
assert Json.stringify(#Number(#Float(100.0))) == "100.0";
assert Json.stringify(#Number(#Float(3.0))) == "3.0";
assert Json.stringify(#Number(#Float(0.5))) == "0.5";
assert Json.stringify(#Number(#Float(-0.0))) == "-0.0";
assert Json.stringify(#Number(#Float(0.0))) == "0.0";
assert Json.stringify(#Number(#Float(0.1))) == "0.1";
assert Json.stringify(#Number(#Float(123.456))) == "123.456";
assert Json.stringify(#Number(#Float(1.5e-10))) == "1.5e-10";
// Positional up to the same magnitudes JavaScript uses, exponential beyond
assert Json.stringify(#Number(#Float(1e20))) == "100000000000000000000.0";
assert Json.stringify(#Number(#Float(1e21))) == "1e+21";
assert Json.stringify(#Number(#Float(1e-6))) == "0.000001";
assert Json.stringify(#Number(#Float(1e-7))) == "1e-7";
// The extremes still survive, where `Float.format(#exact)` collapses them to
// `0.00000000000000000` in compiled wasm
assert Json.stringify(#Number(#Float(1.7976931348623157e308))) == "1.7976931348623157e+308";
assert Json.stringify(#Number(#Float(1e-78))) == "1e-78";
assert Json.stringify(#Number(#Float(5e-324))) == "5e-324";
assert Json.stringify(#Number(#Float(2.2250738585072014e-308))) == "2.2250738585072014e-308";

// Shortest means shortest, including where finding it takes more than rounding
// the digits to each length in turn and asking whether that reads back.
//
// At a power of two the decimals that read back are spread unevenly around the
// value -- the gap below is half the gap above -- so the candidate that reads
// back can be the one *further* from it. `2 ** -24` is exactly
// `5.9604644775390625e-8`, midway between `...062` and `...063` at sixteen
// digits, and only `...063` reads back. Trying only the nearer one prints all
// seventeen. `test/FloatConformance.test.mo` has 16k more of these.
assert Json.stringify(#Number(#Float(5.960464477539063e-8))) == "5.960464477539063e-8";

// Where both candidates read back, it is the nearer one, and an exact tie goes to
// the even digit rather than to the larger candidate -- the rule ECMA-262
// recommends, so that this agrees digit for digit with what JavaScript prints.
// `1370.92657470703125` is exactly midway between the two, and both read back.
assert Json.stringify(#Number(#Float(1370.9265747070312))) == "1370.9265747070312";
// `0.217910610139369964599609375` is not a tie: its eighteenth digit is a 4, so
// it rounds down -- but seventeen digits of it end in `...965`, which would round
// up. The digits the decision is made on have to be the exact ones.
assert Json.stringify(#Number(#Float(0.21791061013936996))) == "0.21791061013936996";

// Strings: only `"`, `\` and the C0 controls are escaped
assert Json.stringify(#String("")) == "\"\"";
assert Json.stringify(#String("hello")) == "\"hello\"";
assert Json.stringify(#String("a\"b")) == "\"a\\\"b\"";
assert Json.stringify(#String("a\\b")) == "\"a\\\\b\"";
assert Json.stringify(#String("\n\r\t")) == "\"\\n\\r\\t\"";
assert Json.stringify(#String("\u{08}\u{0C}")) == "\"\\b\\f\"";
assert Json.stringify(#String("\u{00}")) == "\"\\u0000\"";
assert Json.stringify(#String("\u{01}\u{1F}")) == "\"\\u0001\\u001F\"";
// Above U+001F nothing is escaped, including DEL and the line separators that
// are only special when JSON is embedded in JavaScript.
assert Json.stringify(#String("\u{7F}")) == "\"\u{7F}\"";
assert Json.stringify(#String("\u{2028}\u{2029}")) == "\"\u{2028}\u{2029}\"";
assert Json.stringify(#String("π \u{1D11E}")) == "\"π \u{1D11E}\"";
assert Json.stringify(#String("/")) == "\"/\"";

// Arrays
assert Json.stringify(#Array([])) == "[]";
assert Json.stringify(#Array([#Null])) == "[null]";
assert Json.stringify(#Array([#Null, #Number(#Int(1)), #String("1"), #Object([])])) == "[null,1,\"1\",{}]";
assert Json.stringify(#Array([#Array([#Array([])])])) == "[[[]]]";

// Objects keep key order, duplicate keys, and escape keys like any other string
assert Json.stringify(#Object([])) == "{}";
assert Json.stringify(#Object([("a", #Number(#Int(1)))])) == "{\"a\":1}";
assert Json.stringify(#Object([("b", #Null), ("a", #Null)])) == "{\"b\":null,\"a\":null}";
assert Json.stringify(#Object([("a", #String("b")), ("a", #String("c"))])) == "{\"a\":\"b\",\"a\":\"c\"}";
assert Json.stringify(#Object([("", #Null)])) == "{\"\":null}";
assert Json.stringify(#Object([("a\n\"", #Null)])) == "{\"a\\n\\\"\":null}";

// Nesting
assert Json.stringify(#Object([("x", #Array([#Object([("id", #String("y"))])]))])) == "{\"x\":[{\"id\":\"y\"}]}";

// ---------------------------------------------------------------------------
// parse
//
// The conformance suite checks that valid documents roundtrip and invalid ones
// are refused, but neither notices a parser that is wrong *consistently*. These
// assertions pin the decoded values down.

// For the cases where the decoded value is easier to state as text than as an
// AST literal — a negative zero, or an infinity that moc cannot even spell as a
// float literal.
func render(input : Text) : Text {
  let ?value = Json.parse(input) else return "<rejected>";
  Json.stringify(value)
};

// Literals and structure
assert Json.parse("null") == ?#Null;
assert Json.parse("true") == ?#Bool(true);
assert Json.parse("false") == ?#Bool(false);
assert Json.parse(" \t\r\n[]  ") == ?#Array([]);
assert Json.parse("{}") == ?#Object([]);
assert Json.parse("[1, 2]") == ?#Array([#Number(#Int(1)), #Number(#Int(2))]);

// Object key order and duplicate keys are preserved rather than collapsed
assert Json.parse("{\"b\":1,\"a\":2}") == ?#Object([("b", #Number(#Int(1))), ("a", #Number(#Int(2)))]);
assert Json.parse("{\"a\":1,\"a\":2}") == ?#Object([("a", #Number(#Int(1))), ("a", #Number(#Int(2)))]);

// Integers: no fraction or exponent, and arbitrary precision
assert Json.parse("0") == ?#Number(#Int(0));
assert Json.parse("-1") == ?#Number(#Int(-1));
assert Json.parse("9007199254740993") == ?#Number(#Int(9007199254740993)); // 2^53 + 1, exact
assert Json.parse("123456789012345678901234567890") == ?#Number(#Int(123456789012345678901234567890));
// `-0` has no Int representation, so the sign is dropped; `-0.0` keeps it.
assert Json.parse("-0") == ?#Number(#Int(0));
assert render("-0.0") == "-0.0";
assert render("-0") == "0";

// A fraction or an exponent makes it a Float, even when the value is integral
assert Json.parse("1.0") == ?#Number(#Float(1.0));
assert Json.parse("20e1") == ?#Number(#Float(200.0));
assert Json.parse("1E22") == ?#Number(#Float(1e22));
assert Json.parse("0e1") == ?#Number(#Float(0.0));

// Decimal to double conversion, against moc's own literal parsing as the oracle.
// An implementation that chains Float operations instead of using exact integer
// arithmetic lands one ULP off on several of these.
assert Json.parse("0.1") == ?#Number(#Float(0.1));
assert Json.parse("0.3") == ?#Number(#Float(0.3));
assert Json.parse("123.456") == ?#Number(#Float(123.456));
assert Json.parse("1e23") == ?#Number(#Float(1e23));
assert Json.parse("1.7976931348623157e308") == ?#Number(#Float(1.7976931348623157e308));
assert Json.parse("1e-78") == ?#Number(#Float(1e-78));
// Rounding is to nearest, ties to even: 17 digits is more than a double holds.
assert Json.parse("2.2250738585072011e-308") == ?#Number(#Float(2.225073858507201e-308));
// Subnormals, down to the smallest one
assert Json.parse("2.2250738585072014e-308") == ?#Number(#Float(2.2250738585072014e-308)); // smallest normal
assert Json.parse("1e-320") == ?#Number(#Float(1e-320));
assert Json.parse("5e-324") == ?#Number(#Float(5e-324)); // smallest subnormal
// Below that everything rounds to zero, and above the top it goes to infinity.
assert Json.parse("1e-400") == ?#Number(#Float(0.0));
assert render("1e400") == "inf";
assert render("-1e400") == "-inf";

// `toFloat` reaches the same double from either form of a number, so a consumer
// that wants a Float need not care which form the document used.
assert Json.toFloat(#Float(0.5)) == 0.5;
assert Json.toFloat(#Int(0)) == 0.0;
assert Json.toFloat(#Int(1)) == 1.0;
assert Json.toFloat(#Int(-1)) == -1.0;
// It rounds like a lexeme rather than truncating: 2^53 + 1 is not representable
assert Json.toFloat(#Int(9007199254740993)) == 9007199254740992.0;
// An `Int` past what a double or an `Int64` can hold still converts, where a hop
// through `Int64` would trap
assert Json.parse("123456789012345678901234567890.0")
  == ?#Number(#Float(Json.toFloat(#Int(123456789012345678901234567890))));
assert Json.toFloat(#Int(10 ** 400)) == 1.0 / 0.0;
assert Json.toFloat(#Int(-(10 ** 400))) == -1.0 / 0.0;

// Strings: escapes, including surrogate pairs
assert Json.parse("\"\"") == ?#String("");
assert Json.parse("\"\\\"\\\\\\/\"") == ?#String("\"\\/");
assert Json.parse("\"\\b\\f\\n\\r\\t\"") == ?#String("\u{08}\u{0C}\n\r\t");
assert Json.parse("\"\\u0041\"") == ?#String("A");
assert Json.parse("\"\\u0000\"") == ?#String("\u{00}");
assert Json.parse("\"\\uD834\\uDD1E\"") == ?#String("\u{1D11E}");
assert Json.parse("\"\\uDBFF\\uDFFF\"") == ?#String("\u{10FFFF}");
assert Json.parse("\"\\uabcd\\uABCD\"") == ?#String("\u{ABCD}\u{ABCD}"); // hex is case insensitive

// Rejections that are easy to get wrong
assert Json.parse("") == null;
assert Json.parse("01") == null; // leading zero
assert Json.parse("-01") == null;
assert Json.parse(".5") == null; // no bare fraction
assert Json.parse("5.") == null; // no trailing point
assert Json.parse("+1") == null; // no leading plus
assert Json.parse("1e") == null;
assert Json.parse("0x10") == null;
assert Json.parse("Infinity") == null;
assert Json.parse("NaN") == null;
assert Json.parse("[1,]") == null;
assert Json.parse("{\"a\":1,}") == null;
assert Json.parse("{a:1}") == null; // keys must be quoted
assert Json.parse("[1] [2]") == null; // trailing content
assert Json.parse("\"unterminated") == null;
assert Json.parse("\"\u{01}\"") == null; // unescaped control character
assert Json.parse("\"\\uD800\"") == null; // lone surrogate has no Char
assert Json.parse("\"\\uD800\\uD800\"") == null;
assert Json.parse("\"\\uDC00\"") == null; // low surrogate first
assert Json.parse("\"\\x\"") == null;
assert Json.parse("\u{FEFF}{}") == null; // a BOM is not whitespace
assert Json.parse("\u{0C}[]") == null; // nor is a form feed

// Nesting is bounded, so a hostile document is refused rather than exhausting
// the stack. Exactly `maxDepth` levels are allowed.
func nested(depth : Nat) : Text {
  var open = "";
  var close = "";
  var remaining = depth;
  while (remaining > 0) {
    open #= "[";
    close #= "]";
    remaining -= 1;
  };
  open # close
};
assert Json.parse(nested(Json.maxDepth)) != null;
assert Json.parse(nested(Json.maxDepth + 1)) == null;