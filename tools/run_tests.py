#!/usr/bin/env python3
"""Unified test runner for lang-parsers.

Discovers and runs positive tests, negative (must-reject) tests, golden
AST tests, and curated example files for each language parser.
"""

import argparse
import glob
import os
import subprocess
import sys

LANGUAGES = {
    "c": {"exts": [".c"], "file_arg": True, "uniform_cli": True},
    "fortran": {"exts": [".f", ".f90"], "file_arg": True, "uniform_cli": True},
    "javascript": {"exts": [".js"], "file_arg": True, "uniform_cli": True},
    "python": {"exts": [".py"], "file_arg": True, "uniform_cli": True},
    "sql": {"exts": [".sql"], "file_arg": True, "uniform_cli": True},
}


def find_files(directory, exts):
    """Return sorted paths in directory matching any extension in exts."""
    if not os.path.isdir(directory):
        return []
    matches = []
    for ext in exts:
        matches.extend(glob.glob(os.path.join(directory, "*" + ext)))
    return sorted(matches)


def run_parser(parser_bin, filepath, use_file_arg, extra_args=None):
    """Invoke a parser binary on filepath and return CompletedProcess."""
    cmd = [parser_bin]
    if extra_args:
        cmd.extend(extra_args)
    if use_file_arg:
        cmd.append(filepath)
        return subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
    with open(filepath, "r", encoding="utf-8", errors="replace") as handle:
        return subprocess.run(
            cmd,
            stdin=handle,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )


def test_positive(lang, parser_bin, cfg, verbose):
    """Run all positive tests and examples for one language."""
    exts = cfg["exts"]
    files = []
    files.extend(find_files(os.path.join(lang, "tests"), exts))
    files.extend(find_files(os.path.join(lang, "tests", "positive"), exts))
    files.extend(find_files(os.path.join(lang, "examples"), exts))

    passed = 0
    failed = 0
    for path in files:
        res = run_parser(parser_bin, path, cfg["file_arg"])
        if res.returncode == 0:
            passed += 1
            if verbose:
                print(f"  PASS [pos] {path}")
        else:
            failed += 1
            print(f"  FAIL [pos] {path} (exit {res.returncode})")
            if res.stderr.strip():
                for line in res.stderr.strip().splitlines()[:10]:
                    print(f"    stderr: {line}")
    return passed, failed


def test_negative(lang, parser_bin, cfg, verbose):
    """Run all negative (must-reject) tests for one language."""
    files = find_files(os.path.join(lang, "tests", "negative"), cfg["exts"])
    passed = 0
    failed = 0
    for path in files:
        res = run_parser(parser_bin, path, cfg["file_arg"])
        if res.returncode != 0:
            passed += 1
            if verbose:
                print(f"  PASS [neg] {path}")
        else:
            failed += 1
            print(f"  FAIL [neg] {path} (expected parse failure, got exit 0)")
    return passed, failed


def test_golden_ast(lang, parser_bin, cfg, verbose):
    """Run golden AST comparison tests for one language."""
    files = find_files(os.path.join(lang, "tests", "ast"), cfg["exts"])
    passed = 0
    failed = 0
    for path in files:
        base, _ = os.path.splitext(path)
        expected_path = base + ".ast"
        if not os.path.isfile(expected_path):
            failed += 1
            print(f"  FAIL [ast] {path} (missing golden file {expected_path})")
            continue
        res = run_parser(parser_bin, path, cfg["file_arg"], ["--ast"])
        if res.returncode != 0:
            failed += 1
            print(f"  FAIL [ast] {path} (exit {res.returncode})")
            if res.stderr.strip():
                for line in res.stderr.strip().splitlines()[:10]:
                    print(f"    stderr: {line}")
            continue
        with open(expected_path, "r", encoding="utf-8") as handle:
            expected = handle.read()
        if res.stdout == expected:
            passed += 1
            if verbose:
                print(f"  PASS [ast] {path}")
        else:
            failed += 1
            print(f"  FAIL [ast] {path} (AST output mismatch)")
            if verbose:
                print(f"    expected:\n{expected}")
                print(f"    actual:\n{res.stdout}")
    return passed, failed


def test_cli_modes(lang, parser_bin, cfg, verbose):
    """Smoke-test --ast, --dot, --tokens if CLI flag support is present."""
    if not cfg.get("uniform_cli", False):
        return 0, 0
    files = find_files(os.path.join(lang, "examples"), cfg["exts"])
    if not files:
        files = find_files(os.path.join(lang, "tests"), cfg["exts"])
    if not files:
        return 0, 0

    sample = files[0]
    passed = 0
    failed = 0
    for flag in ("--ast", "--dot", "--tokens"):
        res = run_parser(parser_bin, sample, True, [flag])
        ok = res.returncode == 0 and len(res.stdout.strip()) > 0
        if flag == "--dot":
            ok = ok and "digraph" in res.stdout
        if ok:
            passed += 1
            if verbose:
                print(f"  PASS [cli {flag}] {sample}")
        else:
            failed += 1
            print(f"  FAIL [cli {flag}] {sample} (exit {res.returncode})")
            if res.stderr.strip():
                print(f"    stderr: {res.stderr.strip()}")
    # Also verify stdin mode works when no file argument is passed.
    stdin_args = ["--ast"]
    if lang == "fortran" and sample.endswith(".f"):
        stdin_args = ["--fixed", "--ast"]
    res = run_parser(parser_bin, sample, False, stdin_args)
    if res.returncode == 0 and len(res.stdout.strip()) > 0:
        passed += 1
        if verbose:
            print(f"  PASS [cli stdin] {sample}")
    else:
        failed += 1
        print(f"  FAIL [cli stdin] {sample} (exit {res.returncode})")
    return passed, failed


def main():
    parser = argparse.ArgumentParser(
        description="Run parser tests for lang-parsers."
    )
    parser.add_argument(
        "--lang",
        choices=sorted(LANGUAGES.keys()),
        help="Run tests for a single language.",
    )
    parser.add_argument(
        "-v",
        "--verbose",
        action="store_true",
        help="Print every passing test.",
    )
    args = parser.parse_args()

    targets = [args.lang] if args.lang else list(LANGUAGES.keys())
    total_passed = 0
    total_failed = 0

    for lang in targets:
        cfg = LANGUAGES[lang]
        parser_bin = os.path.join(lang, "parser")
        if not os.path.isfile(parser_bin):
            print(f"=== {lang}: missing binary {parser_bin} ===")
            total_failed += 1
            continue
        print(f"=== {lang} ===")
        p1, f1 = test_positive(lang, parser_bin, cfg, args.verbose)
        p2, f2 = test_negative(lang, parser_bin, cfg, args.verbose)
        p3, f3 = test_golden_ast(lang, parser_bin, cfg, args.verbose)
        p4, f4 = test_cli_modes(lang, parser_bin, cfg, args.verbose)
        passed = p1 + p2 + p3 + p4
        failed = f1 + f2 + f3 + f4
        total_passed += passed
        total_failed += failed
        print(f"  {passed} passed, {failed} failed")

    print(f"\nTotal: {total_passed} passed, {total_failed} failed")
    return 1 if total_failed else 0


if __name__ == "__main__":
    sys.exit(main())
