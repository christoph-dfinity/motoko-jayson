#!/usr/bin/env python3
"""Regenerate test/JsonTestSuite.mo from the JSONTestSuite corpus.

JSONTestSuite (https://github.com/nst/JSONTestSuite) is the de-facto conformance
corpus for JSON parsers. Its `test_parsing` directory names cases by prefix:

  y_*  every conforming parser MUST accept
  n_*  every conforming parser MUST reject
  i_*  implementation-defined (lone surrogates, huge numbers, ...)

Motoko tests have no filesystem access, so the documents are vendored into a
Motoko source file as string literals rather than read at runtime.

Usage:
    scripts/gen-conformance.py [path/to/JSONTestSuite]

With no argument the pinned revision is cloned into a temporary directory.
"""

import os
import subprocess
import sys
import tempfile

REPO = "https://github.com/nst/JSONTestSuite.git"
# Pinned so regenerating is reproducible.
REV = "1ef36fa01286573e846ac449e8683f8833c5b26a"

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "test", "JsonTestSuite.mo")


def motoko_literal(text: str) -> str:
    """Escape a Python str into a Motoko text literal.

    Only `"` and `\\` strictly need escaping, but anything outside printable
    ASCII is escaped too so the generated file stays reviewable in a diff and
    can't be mangled by editors or by trailing-whitespace stripping.
    """
    out = ['"']
    for ch in text:
        if ch == '"':
            out.append('\\"')
        elif ch == "\\":
            out.append("\\\\")
        elif " " <= ch <= "~":
            out.append(ch)
        else:
            out.append("\\u{%X}" % ord(ch))
    out.append('"')
    return "".join(out)


def clone_pinned() -> str:
    tmp = tempfile.mkdtemp(prefix="JSONTestSuite-")
    subprocess.run(["git", "init", "-q", tmp], check=True)
    subprocess.run(["git", "-C", tmp, "remote", "add", "origin", REPO], check=True)
    subprocess.run(["git", "-C", tmp, "fetch", "-q", "--depth", "1", "origin", REV], check=True)
    subprocess.run(["git", "-C", tmp, "checkout", "-q", "FETCH_HEAD"], check=True)
    return tmp


# Documents larger than this are left out: the only two are 100k- and 250k-deep
# nesting, which exist to probe recursion limits and would otherwise dominate the
# generated file. `test/Conformance.test.mo` rebuilds those shapes at runtime.
MAX_BYTES = 4096


def collect(parsing_dir: str, prefix: str):
    """Returns (cases, skipped) where skipped explains each omission."""
    cases = []
    skipped = []
    for name in sorted(os.listdir(parsing_dir)):
        if not name.startswith(prefix) or not name.endswith(".json"):
            continue
        raw = open(os.path.join(parsing_dir, name), "rb").read()
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError:
            # Some n_/i_ cases are deliberately invalid UTF-8. Motoko Text is a
            # sequence of Unicode scalar values and cannot represent them, so
            # they are untestable through a `Text`-based API.
            skipped.append((name, "not UTF-8"))
            continue
        if len(raw) > MAX_BYTES:
            skipped.append((name, "%d bytes" % len(raw)))
            continue
        cases.append((name[: -len(".json")], text))
    return cases, skipped


def main() -> int:
    if len(sys.argv) > 1:
        checkout = sys.argv[1]
    else:
        print("cloning %s @ %s" % (REPO, REV[:12]), file=sys.stderr)
        checkout = clone_pinned()

    parsing_dir = os.path.join(checkout, "test_parsing")
    if not os.path.isdir(parsing_dir):
        print("error: %s is not a JSONTestSuite checkout" % checkout, file=sys.stderr)
        return 1

    accept, accept_skipped = collect(parsing_dir, "y_")
    reject, reject_skipped = collect(parsing_dir, "n_")
    numbers, number_skipped = collect(parsing_dir, "i_number_")
    if not accept or not reject or not numbers:
        print("error: no y_*/n_*/i_number_* cases found in %s" % parsing_dir, file=sys.stderr)
        return 1

    skipped = accept_skipped + reject_skipped + number_skipped

    lines = [
        "// GENERATED FILE - do not edit by hand.",
        "//",
        "// Source: %s" % REPO,
        "//         test_parsing/{y,n,i_number}_*.json @ %s" % REV,
        "// Regenerate with: scripts/gen-conformance.py",
        "//",
        "// The i_* cases are the ones RFC 8259 leaves to the implementation, so they",
        "// are not pass/fail and are not part of the accept/reject corpora. The",
        "// i_number_* ones are carried anyway: what a parser does with an exponent or",
        "// an integer too large for it is a decision rather than a free choice, and",
        "// test/Conformance.test.mo pins the decision this library made. The rest of",
        "// the i_* cases, which are about lone surrogates and encoding, are left out.",
    ]
    if skipped:
        lines += [
            "//",
            "// %d case(s) omitted:" % len(skipped),
        ]
        for name, why in skipped:
            lines.append("//   %s (%s)" % (name, why))
    lines += [
        "",
        "module {",
        "",
        "  /// Documents that every conforming JSON parser must accept, as",
        "  /// (case name, document) pairs. Documents are stored verbatim,",
        "  /// including insignificant whitespace and trailing newlines.",
        "  public let accept : [(Text, Text)] = [",
    ]
    for name, text in accept:
        lines.append("    (%s, %s)," % (motoko_literal(name), motoko_literal(text)))
    lines += [
        "  ];",
        "",
        "  /// Documents that every conforming JSON parser must reject.",
        "  public let reject : [(Text, Text)] = [",
    ]
    for name, text in reject:
        lines.append("    (%s, %s)," % (motoko_literal(name), motoko_literal(text)))
    lines += [
        "  ];",
        "",
        "  /// Documents whose numbers are outside what RFC 8259 requires a parser to",
        "  /// handle: exponents and integers with no bound on their size. Accepting",
        "  /// them is a choice, and so is what they decode to.",
        "  public let implementationDefinedNumbers : [(Text, Text)] = [",
    ]
    for name, text in numbers:
        lines.append("    (%s, %s)," % (motoko_literal(name), motoko_literal(text)))
    lines += [
        "  ];",
        "",
        "};",
        "",
    ]

    with open(OUT, "w") as f:
        f.write("\n".join(lines))

    print(
        "wrote %s (%d accept, %d reject, %d implementation-defined numbers, %d omitted)"
        % (OUT, len(accept), len(reject), len(numbers), len(skipped)),
        file=sys.stderr,
    )
    for name, why in skipped:
        print("  omitted %s (%s)" % (name, why), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
