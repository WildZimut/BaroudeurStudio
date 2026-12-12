#!/usr/bin/env python3
"""Publie l'erreur essentielle d'un journal d'echec en annotation GitHub.

Les journaux du runner ne sont lisibles qu'avec des droits d'administration
et les artefacts ne sont pas toujours accessibles : les annotations restent
le seul canal fiable pour diagnostiquer un echec depuis l'exterieur.

Usage : python3 .github/scripts/annotate_log_tail.py build.log [lignes]
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

DEFAULT_LINES = 40
MAX_LINES = 80
MAX_MESSAGE = 6000
KEYWORDS = re.compile(
    r"(FAILURE|What went wrong|Caused by|e: |error:|Error:|ERROR"
    r"|Execution failed|A problem occurred|Unsupported|requires at least"
    r"|Could not|not found)",
)


def select_lines(lines: list[str], limit: int) -> list[str]:
    interesting: list[str] = []
    for index, line in enumerate(lines):
        if KEYWORDS.search(line):
            interesting.extend(lines[index:index + 4])
        if len(interesting) >= MAX_LINES:
            break
    if interesting:
        return interesting[:MAX_LINES]
    return lines[-limit:]


def emit(message: str) -> None:
    encoded = message.replace("\r", "").replace("\n", "%0A")[:MAX_MESSAGE]
    print(f"::error::{encoded}")


def main() -> int:
    if len(sys.argv) < 2:
        print("::error::Aucun journal fourni a annotate_log_tail.py")
        return 0

    log_path = Path(sys.argv[1])
    limit = int(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_LINES

    if not log_path.is_file():
        print(f"::error::Journal introuvable : {log_path}")
        return 0

    lines = [
        line.rstrip()
        for line in log_path.read_text(encoding="utf-8", errors="replace").splitlines()
        if line.strip()
    ]
    if not lines:
        print(f"::error::Journal vide : {log_path}")
        return 0

    emit(f"Extrait de {log_path} :\n" + "\n".join(select_lines(lines, limit)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
