"""Tiny script to exercise basedpyright + ruff.

Open in any editor:
  - basedpyright should resolve the type alias, complain about the
    intentional type mismatch in `bad_call`, and offer completion on
    `dataclass`-generated attributes.
  - ruff should flag the unused import below and reformat on save.
"""

from __future__ import annotations

import json  # ruff (F401): imported but unused — left here on purpose.
from dataclasses import dataclass


@dataclass
class Editor:
    name: str
    lsps: list[str]


def describe(editor: Editor) -> str:
    return f"{editor.name} drives {len(editor.lsps)} LSP(s)"


def bad_call() -> str:
    # basedpyright should flag this: Editor expects list[str], not int.
    return describe(Editor(name="vscode", lsps=123))


if __name__ == "__main__":
    helix = Editor(name="helix", lsps=["rust-analyzer", "nixd", "basedpyright"])
    print(describe(helix))
