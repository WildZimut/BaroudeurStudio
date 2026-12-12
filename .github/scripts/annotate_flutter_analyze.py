#!/usr/bin/env python3
"""Publie la sortie de `flutter analyze` en annotations GitHub.

Les journaux du runner ne sont lisibles qu'avec des droits d'administration
sur le depot ; les annotations, elles, sont visibles sur la pull request et
via l'API. Ce script ne fait jamais echouer le job : l'etape `Analyze`
reste la seule a decider du succes.

Usage : python3 .github/scripts/annotate_flutter_analyze.py analyze.log
"""

from __future__ import annotations

import sys
from pathlib import Path

LEVELS = {"ERROR": "error", "WARNING": "warning", "INFO": "notice"}
FALLBACK_LINES = 12
MAX_MESSAGE = 900


def parse_machine_line(line: str) -> list[str] | None:
    """Retourne les champs de `--format machine`, ou None."""
    parts = line.split("|", 7)
    if len(parts) != 8 or parts[0] not in LEVELS:
        return None
    return parts


def emit(level: str, message: str, **attributes: str) -> None:
    details = ",".join(f"{key}={value}" for key, value in attributes.items())
    prefix = f"::{level} {details}::" if details else f"::{level}::"
    print(prefix + message.replace("\n", " ")[:MAX_MESSAGE])


def main() -> int:
    log_path = Path(sys.argv[1] if len(sys.argv) > 1 else "analyze.log")
    if not log_path.is_file():
        emit("error", f"Sortie de l'analyse introuvable : {log_path}")
        return 0

    lines = [line.rstrip() for line in log_path.read_text(
        encoding="utf-8", errors="replace").splitlines() if line.strip()]
    if not lines:
        emit("notice", "Le linter n'a produit aucune sortie.")
        return 0

    counts: dict[str, int] = {}
    annotated = 0
    for line in lines:
        fields = parse_machine_line(line)
        if fields is None:
            continue
        severity, _kind, code, file, number, column, _length, message = fields
        emit(
            LEVELS[severity],
            message,
            file=file,
            line=number,
            col=column,
            title=code,
        )
        counts[severity] = counts.get(severity, 0) + 1
        annotated += 1

    if annotated == 0:
        for line in lines[:FALLBACK_LINES]:
            emit("error", line)

    summary = ", ".join(f"{name} {value}" for name, value in sorted(counts.items()))
    emit("notice", f"Diagnostics du linter : {summary or 'aucun exploitable'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
