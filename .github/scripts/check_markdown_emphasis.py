#!/usr/bin/env python3
"""Markdown 加粗闭合守卫（emphasis flanking guard）。

CommonMark 的强调标记不是「成对出现就生效」，而是先按 *左/右翼*（left-flanking /
right-flanking）判定每个 `**` 能否开、能否闭合，再在分隔符栈里配对。中文文档最容易
踩的坑是**闭合标记**后面紧跟汉字：

    不是只存储在本机。**学校或其他运营方决定……**

闭合 `**` 的前一个字符是句号（标点、非空白），后一个字符是汉字（非空白、非标点），
于是 isRightFlanking=false —— 这个 `**` 无法闭合，渲染结果里星号原样露出来。
GitHub、Typora 等实现同理。仓库文档直接作为 asset 打包进 App（docs/legal/），
所以这类文本会原样出现在协议页面上。

本脚本按 CommonMark 规范复现判定与配对，只检查 `**`（加粗），跳过围栏代码块与
行内代码，找出「按规范无法成对」的定型残留，并以退出码 1 失败。

修法（择一）：把句末标点移到加粗之外（`……本机。**后面**` → `……本机**。**后面`），
或在闭合 `**` 之后补一个空格——后者会留下视觉空隙，仅在不便改语序时使用。

用法::

    python .github/scripts/check_markdown_emphasis.py [--root .] [--quiet]

退出码：``0`` 全部通过，``1`` 存在无法闭合的加粗标记。
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

# Unicode 空白（CommonMark unicode whitespace character）
WS = '\u0020\u0009\u000a\u000c\u000d\u00a0\u1680\u2000-\u200a\u202f\u205f\u3000'

# Unicode 标点（P* 类别里的常见子集，加上 ASCII 标点）。中文文档用到的全角标点、
# 顿号、书名号、破折号等都在其中。
PUNCT = (
    '\u0021-\u002f\u003a-\u0040\u005b-\u0060\u007b-\u007e'
    '\u00a1\u00a7\u00ab\u00b6\u00b7\u00bb\u00bf'
    '\u2010-\u2027\u2030-\u2043\u2045-\u2051\u2053-\u205e'
    '\u3001-\u3003\u3008-\u3011\u3014-\u301f\u3030\u303d\u30a0\u30fb'
    '\ufe10-\ufe19\ufe30-\ufe52\ufe54-\ufe61\ufe63\ufe68\ufe6a\ufe6b'
    '\uff01-\uff03\uff05-\uff0a\uff0c-\uff0f\uff1a\uff1b\uff1f\uff20'
    '\uff3b-\uff3d\uff3f\uff5b\uff5d\uff5f-\uff65'
)

_WS_RE = re.compile('[' + WS + ']')
_PUNCT_RE = re.compile('[' + PUNCT + ']')
_FENCE_RE = re.compile(r'^ {0,3}(`{3,}|~{3,})')
# 列表项、标题、引用各自独立成段：跨条目配对没有意义，还会造成误报。
_BLOCK_START_RE = re.compile(r'^ {0,3}(?:[-*+]\s|\d+[.)]\s|>|#{1,6}\s)')
_CODE_SPAN_RE = re.compile(r'(`+)[^`]*?\1')
_RUN_RE = re.compile(r'(?<!\*)\*\*(?!\*)')


def _flanking(text: str, start: int, end: int) -> tuple[bool, bool]:
    """返回该 `**` 的 (canOpen, canClose)。文本边界按空白处理。"""
    pre = text[start - 1] if start > 0 else ' '
    fol = text[end] if end < len(text) else ' '
    pre_ws = _WS_RE.fullmatch(pre) is not None
    fol_ws = _WS_RE.fullmatch(fol) is not None
    pre_punct = (not pre_ws) and _PUNCT_RE.match(pre) is not None
    fol_punct = (not fol_ws) and _PUNCT_RE.match(fol) is not None
    left_flanking = (not fol_ws) and ((not fol_punct) or pre_ws or pre_punct)
    right_flanking = (not pre_ws) and ((not pre_punct) or fol_ws or fol_punct)
    return left_flanking, right_flanking


def _mask_inline_code(text: str) -> str:
    """把行内代码替换成等长占位符，避免把代码里的星号当成强调。"""
    def repl(match: re.Match[str]) -> str:
        return '\x00' * (match.end() - match.start())
    return _CODE_SPAN_RE.sub(repl, text)


def _paragraphs(lines: list[str]) -> list[tuple[int, str]]:
    """按空白行切段，返回 (起始行号, 段落文本)；跳过围栏代码块。"""
    blocks: list[tuple[int, str]] = []
    buf: list[str] = []
    start = 0
    fence: str | None = None
    for number, line in enumerate(lines, 1):
        fence_match = _FENCE_RE.match(line)
        if fence is not None:
            if fence_match and fence_match.group(1)[0] == fence[0] \
                    and len(fence_match.group(1)) >= len(fence):
                fence = None
            continue
        if fence_match:
            if buf:
                blocks.append((start, '\n'.join(buf)))
                buf = []
            fence = fence_match.group(1)
            continue
        if not line.strip():
            if buf:
                blocks.append((start, '\n'.join(buf)))
                buf = []
            continue
        if buf and _BLOCK_START_RE.match(line) and buf[-1].strip():
            blocks.append((start, '\n'.join(buf)))
            buf = []
        if not buf:
            start = number
        buf.append(_mask_inline_code(line))
    if buf:
        blocks.append((start, '\n'.join(buf)))
    return blocks


def _unpaired_runs(text: str) -> list[int]:
    """返回无法配对的 `**` 的偏移。"""
    runs = [(m.start(), m.end()) for m in _RUN_RE.finditer(text)]
    can: list[tuple[int, int, bool, bool]] = [
        (start, end, *_flanking(text, start, end)) for start, end in runs
    ]
    stack: list[int] = []
    paired: set[int] = set()
    for index, (_, _, can_open, can_close) in enumerate(can):
        if can_close and stack:
            paired.add(index)
            paired.add(stack.pop())
        elif can_open:
            stack.append(index)
    return [can[i][0] for i in range(len(can)) if i not in paired]


def check_file(path: Path, root: Path) -> list[str]:
    text = path.read_text(encoding='utf-8')
    if '**' not in text:
        return []
    lines = text.split('\n')
    problems: list[str] = []
    for start_line, block in _paragraphs(lines):
        for offset in _unpaired_runs(block):
            line_no = start_line + block.count('\n', 0, offset)
            snippet_start = max(0, offset - 24)
            snippet_end = min(len(block), offset + 26)
            snippet = block[snippet_start:snippet_end].replace('\n', '⏎')
            problems.append(
                f'{path.relative_to(root)}:{line_no}: 无法配对的 ** —— …{snippet}…'
            )
    return problems


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description='检查 Markdown 加粗标记能否闭合')
    parser.add_argument('--root', default='.', help='仓库根目录，默认为当前目录')
    parser.add_argument('--quiet', action='store_true', help='只输出汇总')
    args = parser.parse_args(argv)

    root = Path(args.root).resolve()
    targets = sorted(
        p for p in list(root.glob('*.md')) + list(root.glob('docs/**/*.md'))
        if p.is_file()
    )
    problems: list[str] = []
    for path in targets:
        problems.extend(check_file(path, root))

    if problems:
        for item in problems:
            print(item)
        print(f'\n共 {len(problems)} 处加粗标记无法按 CommonMark 闭合。'
              '建议把句末标点移到加粗之外（……本机。**后文** → ……本机**。后文）；'
              '补空格会留下视觉空隙。', file=sys.stderr)
        return 1
    if not args.quiet:
        print(f'Markdown emphasis check passed: {len(targets)} files.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
