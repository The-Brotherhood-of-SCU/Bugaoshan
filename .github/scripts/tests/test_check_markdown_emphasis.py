"""``check_markdown_emphasis.py`` 的单元测试。

覆盖四类情况：中文句号后接加粗（左侧齐平规则导致无法闭合）、加空格后通过、
围栏代码块与行内代码里的星号不算强调、以及真实仓库当前状态必须通过。
"""

import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from check_markdown_emphasis import check_file, main

REPO_ROOT = Path(__file__).resolve().parents[3]


class MarkdownEmphasisTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)

    def write(self, name: str, content: str) -> Path:
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding='utf-8')
        return path

    def problems(self, content: str):
        return check_file(self.write('doc.md', content), self.root)

    def test_closing_before_cjk_is_reported(self):
        # 一对无法闭合的标记会同时报出开启与闭合两侧
        self.assertEqual(
            len(self.problems('不是只存储在本机。**学校或其他运营方决定。**学校处理')), 2)

    def test_trailing_space_after_closing_is_fine(self):
        self.assertEqual(self.problems('不是只存储在本机。**学校或其他运营方** 决定。'), [])

    def test_closing_before_punctuation_is_fine(self):
        self.assertEqual(self.problems('**本地保存**：说明。'), [])
        self.assertEqual(self.problems('风险。**请谨慎选择网络环境。**，重要操作以官方为准。'), [])

    def test_bold_inside_list_item_is_fine(self):
        self.assertEqual(self.problems('- **传输限制**：正文。'), [])

    def test_code_blocks_are_ignored(self):
        content = '```\na.**b\n```\n\n行内 `a.**b` 也忽略。\n'
        self.assertEqual(self.problems(content), [])

    def test_headings_with_bold_are_ignored(self):
        self.assertEqual(self.problems('## **标题**文字\n'), [])

    def test_repository_is_clean(self):
        self.assertEqual(main(['--root', str(REPO_ROOT), '--quiet']), 0)


if __name__ == '__main__':
    unittest.main()
