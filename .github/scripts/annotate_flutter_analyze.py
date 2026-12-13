#!/usr/bin/env python3
"""Publie la sortie de `flutter analyze` en annotations GitHub.

Les journaux du runner ne sont lisibles qu'avec des droits d'administration
sur le depot ; les annotations, elles, sont visibles sur la pull request et
via l'API. Les erreurs et avertissements sont publies en premier, car GitHub
tronque les annotations d'une etape.

Ce script ne fait jamais echouer le job : l'etape `Analyze` reste la seule a
decider du succes.

Usage : python3 .github/scripts/annotate_flutter_analyze.py analyze.log
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

LEVELS = {"error": "error", "warning": "warning", "info": "notice"}
ORDER = {"error": 0, "warning": 1, "info": 2}
MAX_MESSAGE = 900
FALLBACK_LINES = 20

CONCISE_PATTERN = re.compile(r"^\s*(error|warning|info)\s+•\s+(?P<body>.*)$")
LOCATION_PATTERN = re.compile(r"^(?P<file>[^:]+):(?P<line>\d+):(?P<col>\d+)$")


class Finding:
    def __init__(
        self,
        severity: str,
        message: str,
        file: str,
        line: str,
        column: str,
        code: str,
    ) -> None:
        self.severity = severity
        self.message = message
        self.file = file
        self.line = line
        self.column = column
        self.code = code


def parse_machine_line(line: str) -> Finding | None:
    """Format `--format machine` : SEVERITY|TYPE|CODE|FILE|LINE|COL|LEN|MSG."""
    parts = line.split("|", 7)
    if len(parts) != 8:
        return None
    severity = parts[0].strip().lower()
    if severity not in LEVELS:
        return None
    return Finding(severity, parts[7].strip(), parts[3], parts[4], parts[5],
                   parts[2])


def parse_concise_line(line: str) -> Finding | None:
    """Format par defaut : `info • message • lib/x.dart:3:1 • code`."""
    match = CONCISE_PATTERN.match(line)
    if match is None:
        return None
    severity = match.group(1)
    body = match.group("body").rstrip()
    parts = body.rsplit(" • ", 2)
    if len(parts) != 3:
        return None
    message, location, code = parts
    located = LOCATION_PATTERN.match(location.strip())
    if located is None:
        return None
    return Finding(
        severity,
        message.strip(),
        located.group("file"),
        located.group("line"),
        located.group("col"),
        code.strip(),
    )


def emit(level: str, message: str, **attributes: str) -> None:
    details = ",".join(f"{key}={value}" for key, value in attributes.items())
    prefix = f"::{level} {details}::" if details else f"::{level}::"
    print(prefix + message.replace("\n", " ")[:MAX_MESSAGE])


def main() -> int:
    log_path = Path(sys.argv[1] if len(sys.argv) > 1 else "analyze.log")
    if not log_path.is_file():
        emit("error", f"Sortie de l'analyse introuvable : {log_path}")
        return 0

    lines = [
        line.rstrip()
        for line in log_path.read_text(encoding="utf-8", errors="replace").splitlines()
        if line.strip()
    ]
    if not lines:
        emit("notice", "Le linter n'a produit aucune sortie.")
        return 0

    findings: list[Finding] = []
    for line in lines:
        finding = parse_machine_line(line) or parse_concise_line(line)
        if finding is not None:
            findings.append(finding)

    if not findings:
        for line in lines[:FALLBACK_LINES]:
            emit("error", line)
        return 0

    findings.sort(key=lambda finding: ORDER[finding.severity])

    counts: dict[str, int] = {}
    for finding in findings:
        emit(
            LEVELS[finding.severity],
            finding.message,
            file=finding.file,
            line=finding.line,
            col=finding.column,
            title=finding.code,
        )
        counts[finding.severity] = counts.get(finding.severity, 0) + 1

    summary = ", ".join(f"{name} {value}" for name, value in sorted(counts.items()))
    emit("notice", f"Diagnostics du linter : {summary}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
