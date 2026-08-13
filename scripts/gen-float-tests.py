#!/usr/bin/env python3
"""Regenerate test/FloatTestSuite.mo from the parse_number_fxx test data.

nigeltao/parse-number-fxx-test-data is the de-facto corpus for decimal-to-binary
float conversion: the same one used by lemire/fast_float, google/wuffs and Go. A
line gives the f16, f32 and f64 bit patterns of a literal, then the literal:

    3D9A 3FB33333 3FF6666666666666 1.4
    7C00 7F800000 7FF0000000000000 123.456e789

Only the f64 column is of use here, and only the lines whose literal is a legal
JSON number: the corpus also carries `+1`, `.5`, `1.`, hex and `inf`, which this
library must reject rather than convert. That filtering is done here, once, so
the generated file is exactly the set of cases that should pass.

Two expectations are emitted per case:

  * the double the lexeme denotes, as a Motoko literal. Written from the f64 bit
    pattern via `repr`, which is shortest-roundtripping, so `moc`'s own literal
    parser reconstructs the same double. That is what makes this an independent
    oracle -- an off-by-one-ulp `parseNumber` cannot agree with it.

  * the text `stringify` must produce for that double. `floatToText` lays floats
    out the way JavaScript's `Number.prototype.toString` does, except that a
    result with neither `.` nor `e` gets `.0` appended (so it reads back as
    `#Float`) and `-0.0` keeps its sign (JavaScript prints `0`). `js_to_string`
    below reimplements that, and `--verify` checks it against a real JavaScript
    engine over every emitted case.

Usage:
    scripts/gen-float-tests.py [path/to/parse-number-fxx-test-data] [--verify]

With no path the pinned files are downloaded to a temporary directory. `--verify`
re-derives every expectation with `node` and fails on any disagreement; it is
worth running whenever the corpus or the layout rules change.
"""

import math
import os
import re
import struct
import subprocess
import sys
import tempfile

REPO = "https://github.com/nigeltao/parse-number-fxx-test-data"
# Pinned so regenerating is reproducible.
REV = "55d79b184b7d8fac2e143e89dc19b766ec4e54b8"
RAW = "https://raw.githubusercontent.com/nigeltao/parse-number-fxx-test-data/%s/data/%s"

# The curated files, in the order their cases are emitted. The corpus also holds
# four `remyoudompheng-fptest-*` files plus `google-double-conversion.txt` and
# `ulfjack-ryu.txt`, ~250MB of machine-generated cases between them. They are
# left out: the files below are the ones extracted from hand-written test suites,
# so they are where the interesting cases are concentrated, and they already take
# the generated file to the limit of what is comfortable to compile.
FILES = [
    # Oddities collected by the corpus itself: exponents that overflow an i32/i64,
    # thousands of leading or trailing zeros, values on the subnormal boundary.
    "more-test-cases.txt",
    # From lemire/fast_float and Tencent/rapidjson: the two hand-written suites
    # closest to this library's job, a JSON parser's numbers included.
    "lemire-fast-float.txt",
    "tencent-rapidjson.txt",
    # From google/wuffs, whose parser is tested against every entry here.
    "google-wuffs.txt",
    # From Freetype 2.7. Mostly ordinary magnitudes -- breadth rather than depth.
    "freetype-2-7.txt",
]

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "test", "FloatTestSuite.mo")

# RFC 8259's number grammar. The corpus is full of lexemes JSON has no place for.
JSON_NUMBER = re.compile(r"-?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][-+]?[0-9]+)?\Z")

# Lexemes longer than this are dropped. The corpus runs to literals of several
# thousand digits, which say nothing a few hundred do not and would dominate the
# generated file.
MAX_LEXEME = 400


def decompose(value: float):
    """Split a positive finite double into its shortest digits and exponent.

    Returns `(digits, n)` with no trailing zeros, such that the value is
    `0.<digits> * 10 ** n` -- the `k` and `n` of the ECMAScript `Number::toString`
    algorithm. `repr` is what makes the digits the shortest ones that roundtrip.
    """
    text = repr(value)
    if "e" in text:
        mantissa, exponent = text.split("e")
        exponent = int(exponent)
    else:
        mantissa, exponent = text, 0
    whole, _, fraction = mantissa.partition(".")
    digits = whole + fraction
    significant = digits.lstrip("0")
    # Leading zeros shift the point without being digits of the result.
    n = len(whole) + exponent - (len(digits) - len(significant))
    significant = significant.rstrip("0")
    if significant == "":
        return "0", 1
    return significant, n


def js_to_string(value: float) -> str:
    """`Number.prototype.toString` for a finite double, per ECMA-262 6.1.6.1.20.

    Negative zero comes back as `0`, as it does in JavaScript. `rendered` is where
    the sign is put back.
    """
    if value < 0:
        return "-" + js_to_string(-value)
    if value == 0:
        return "0"

    digits, n = decompose(value)
    k = len(digits)
    if k <= n <= 21:
        return digits + "0" * (n - k)
    if 0 < n <= 21:
        return digits[:n] + "." + digits[n:]
    if -6 < n <= 0:
        return "0." + "0" * -n + digits
    mantissa = digits if k == 1 else digits[0] + "." + digits[1:]
    exponent = n - 1
    return "%s%s%d" % (mantissa, "e+" if exponent >= 0 else "e-", abs(exponent))


def has_sign_bit(value: float) -> bool:
    """True for negative values including -0.0, which compares equal to 0.0."""
    return struct.pack(">d", value)[0] & 0x80 != 0


def rendered(value: float) -> str:
    """The text `Json.stringify` must produce for a finite double.

    JavaScript's layout, plus the two places this library deliberately differs:
    every result carries a `.` or an `e` so that reparsing yields `#Float` rather
    than `#Int`, and negative zero keeps its sign.
    """
    text = js_to_string(value)
    if has_sign_bit(value) and not text.startswith("-"):
        text = "-" + text
    if "." not in text and "e" not in text:
        text += ".0"
    return text


def motoko_literal(value: float) -> str:
    """A Motoko float literal for a finite double.

    `repr` roundtrips exactly, so this denotes the same double as long as `moc`
    rounds literals correctly -- which is the property being leaned on. A `.` is
    forced into the mantissa because a bare `1e16` is also an integer literal in
    Motoko, and reading these as `Float` should not depend on the annotation.
    """
    text = repr(value)
    mantissa, marker, exponent = text.partition("e")
    if "." not in mantissa:
        mantissa += ".0"
    return mantissa + marker + exponent


def fetch(directory: str) -> None:
    """Download the pinned files with `curl`.

    Shelling out rather than using `urllib`, which on a Python that was installed
    without a certificate store -- the python.org macOS builds, among others --
    cannot verify the connection and fails before it starts.
    """
    for name in FILES:
        print("  fetching %s" % name, file=sys.stderr)
        subprocess.run(
            ["curl", "-sSf", "-o", os.path.join(directory, name), RAW % (REV, name)],
            check=True,
        )


def collect(data_dir: str):
    """Returns (cases, overflow, stats).

    `cases` are (lexeme, double, rendering) for lexemes denoting a finite double,
    `overflow` are (lexeme, negative) for those that do not.
    """
    cases = []
    overflow = []
    seen = set()
    stats = {"lines": 0, "not json": 0, "too long": 0, "duplicate": 0}

    for name in FILES:
        path = os.path.join(data_dir, name)
        with open(path) as handle:
            for line in handle:
                line = line.rstrip("\n")
                if not line:
                    continue
                stats["lines"] += 1
                # Fixed columns: f16, f32, f64, then the literal verbatim. The
                # literal may itself contain spaces in principle, so it is taken
                # as the remainder of the line rather than split on whitespace.
                bits, lexeme = line[14:30], line[31:]
                if not JSON_NUMBER.match(lexeme):
                    stats["not json"] += 1
                    continue
                if len(lexeme) > MAX_LEXEME:
                    stats["too long"] += 1
                    continue
                if lexeme in seen:
                    stats["duplicate"] += 1
                    continue
                seen.add(lexeme)

                value = struct.unpack(">d", bytes.fromhex(bits))[0]
                if not math.isfinite(value):
                    overflow.append((lexeme, value < 0))
                else:
                    cases.append((lexeme, value, rendered(value)))

    return cases, overflow, stats


def verify_with_node(cases) -> int:
    """Re-derive every rendering with a real JavaScript engine.

    `js_to_string` is a reimplementation of a spec, and a reimplementation can be
    wrong in exactly the direction that would make a wrong expectation look right.
    """
    script = """
const lines = require("fs").readFileSync(0, "utf8").split("\\n");
const out = [];
for (const line of lines) {
  if (!line) continue;
  const value = Buffer.from(line, "hex").readDoubleBE(0);
  let text = value.toString();
  if (Object.is(value, -0)) text = "-" + text;
  if (!text.includes(".") && !text.includes("e")) text += ".0";
  out.push(text);
}
process.stdout.write(out.join("\\n"));
"""
    payload = "\n".join(struct.pack(">d", value).hex() for _, value, _ in cases)
    result = subprocess.run(
        ["node", "-e", script], input=payload, capture_output=True, text=True, check=True
    )
    produced = result.stdout.split("\n")
    if len(produced) != len(cases):
        print("error: node returned %d renderings for %d cases" % (len(produced), len(cases)), file=sys.stderr)
        return 1

    mismatches = 0
    for (lexeme, _, expected), actual in zip(cases, produced):
        if expected != actual:
            mismatches += 1
            if mismatches <= 10:
                print("  %s: expected %s, node says %s" % (lexeme, expected, actual), file=sys.stderr)
    if mismatches:
        print("error: %d rendering(s) disagree with node" % mismatches, file=sys.stderr)
        return 1
    print("verified %d rendering(s) against node" % len(cases), file=sys.stderr)
    return 0


def main() -> int:
    arguments = [a for a in sys.argv[1:] if a != "--verify"]
    verify = "--verify" in sys.argv[1:]

    if arguments:
        data_dir = os.path.join(arguments[0], "data")
        if not os.path.isdir(data_dir):
            data_dir = arguments[0]
        if not all(os.path.isfile(os.path.join(data_dir, name)) for name in FILES):
            print("error: %s does not hold the corpus data files" % data_dir, file=sys.stderr)
            return 1
    else:
        print("downloading %s @ %s" % (REPO, REV[:12]), file=sys.stderr)
        data_dir = tempfile.mkdtemp(prefix="parse-number-fxx-")
        fetch(data_dir)

    cases, overflow, stats = collect(data_dir)
    if not cases:
        print("error: no usable cases found in %s" % data_dir, file=sys.stderr)
        return 1

    if verify:
        if verify_with_node(cases) != 0:
            return 1

    lines = [
        "// GENERATED FILE - do not edit by hand.",
        "//",
        "// Source: %s" % REPO,
        "//         data/*.txt @ %s" % REV,
        "// Regenerate with: scripts/gen-float-tests.py",
        "//",
        "// Files used, in order: %s" % ", ".join(FILES),
        "//",
        "// %d line(s) read: %d kept, %d not JSON numbers, %d over %d characters,"
        % (stats["lines"], len(cases) + len(overflow), stats["not json"], stats["too long"], MAX_LEXEME),
        "// %d duplicate(s) of a lexeme already listed." % stats["duplicate"],
        "",
        "module {",
        "",
        "  /// Lexemes that denote a finite double, as",
        "  /// (lexeme, the double it denotes, how `stringify` must render it).",
        "  ///",
        "  /// The double is written as the shortest literal that roundtrips, so it is",
        "  /// `moc`'s literal parser that decides what it means, not this library's.",
        "  /// The rendering is what JavaScript prints, except that it always carries a",
        "  /// `.` or an `e`, and that negative zero keeps its sign.",
        "  public let cases : [(Text, Float, Text)] = [",
    ]
    for lexeme, value, text in cases:
        lines.append('    ("%s", %s, "%s"),' % (lexeme, motoko_literal(value), text))
    lines += [
        "  ];",
        "",
        "  /// Lexemes too large for a double, as (lexeme, is it negative). JSON puts no",
        "  /// bound on an exponent, so these are valid documents that have to come back",
        "  /// as an infinity rather than as a wrapped or clamped finite value.",
        "  public let overflow : [(Text, Bool)] = [",
    ]
    for lexeme, negative in overflow:
        lines.append('    ("%s", %s),' % (lexeme, "true" if negative else "false"))
    lines += [
        "  ];",
        "",
        "};",
        "",
    ]

    with open(OUT, "w") as handle:
        handle.write("\n".join(lines))

    print(
        "wrote %s (%d finite, %d overflow, from %d lines)"
        % (OUT, len(cases), len(overflow), stats["lines"]),
        file=sys.stderr,
    )
    for reason in ("not json", "too long", "duplicate"):
        print("  %d %s" % (stats[reason], reason), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
