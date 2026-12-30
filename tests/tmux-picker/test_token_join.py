"""Tests for token-join.awk, the step that joins URLs and paths split at the pane edge.

The awk program lives beside the tmux scripts. Each test feeds pane text to
awk with a given width and compares the output.
"""

import subprocess
from pathlib import Path

import pytest

AWK_PROGRAM = Path(__file__).parents[2] / ".config/tmux/scripts/token-join.awk"

URL = (
    "https://ui.monkfish.obp.outerbounds.com/dashboard/runs/p/default/"
    "PLWeeklyAIFlow/argo-weeklyplaisummary.prod.plweeklyaiflow-1798110000/"
    "pull_data/t-e00e6a11"
)
WIDTH = 129


def run_join(text: str, width: int = WIDTH) -> str:
    result = subprocess.run(
        ["awk", "-v", f"width={width}", "-f", str(AWK_PROGRAM)],
        input=text,
        capture_output=True,
        text=True,
        check=True,
    )
    return result.stdout


def split_at(text: str, length: int) -> tuple[str, str]:
    return text[:length], text[length:]


def test_joins_url_split_at_full_width() -> None:
    # First line is 128 columns with a leading pad, matching the measured sample.
    first, rest = split_at(URL, 128 - len(" t='"))
    text = f" t='{first}\n {rest}\n"
    assert run_join(text) == f" t='{URL}\n"


def test_joins_at_tolerance_edge() -> None:
    # 127 columns is WIDTH - 2, the lowest length that still counts as full width.
    first, rest = split_at(URL, 127)
    assert run_join(f"{first}\n{rest}\n") == f"{URL}\n"


def test_no_join_when_line_has_slack() -> None:
    # 119 columns is ten short of the edge, so the break was a word wrap.
    first, rest = split_at(URL, 119)
    text = f"{first}\n{rest}\n"
    assert run_join(text) == text


def test_joins_file_path_split_at_full_width() -> None:
    path = "/Users/jordan.pierre/" + "a-long-directory-name/" * 6 + "file.py:123"
    first, rest = split_at(path, 127)
    assert run_join(f"{first}\n{rest}\n") == f"{path}\n"


def test_chains_three_full_width_lines() -> None:
    token = ("abc/" * 70)[:260]
    a, b, c = token[:127], token[127:254], token[254:]
    assert run_join(f"{a}\n{b}\n{c}\n") == f"{token}\n"


@pytest.mark.parametrize("next_line", ["- item", "* item", "2. step"])
def test_list_marker_stops_join(next_line: str) -> None:
    first, _ = split_at(URL, 127)
    text = f"{first}\n{next_line}\n"
    assert run_join(text) == text


def test_blank_line_stops_join() -> None:
    first, rest = split_at(URL, 127)
    text = f"{first}\n\n{rest}\n"
    assert run_join(text) == text


def test_unchanged_when_no_split() -> None:
    short_url = URL[:100]
    text = f" {short_url}\nnext line\n"
    assert run_join(text) == text


def test_zero_width_passes_text_through() -> None:
    first, rest = split_at(URL, 127)
    text = f"{first}\n{rest}\n"
    assert run_join(text, width=0) == text


@pytest.mark.parametrize("pad", [" ", "   "])
def test_leading_pad_on_continuation_is_removed(pad: str) -> None:
    first, rest = split_at(URL, 127)
    assert run_join(f"{first}\n{pad}{rest}\n") == f"{URL}\n"
