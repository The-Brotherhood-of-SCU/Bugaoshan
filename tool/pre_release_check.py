#!/usr/bin/env python3
"""Bugaoshan 发布前检查。

用法:
    python tool/pre_release_check.py            # PR 门禁：检查 CHANGELOG 状态与不变量
    python tool/pre_release_check.py X.Y.Z      # 正式版发布前严格检查（指定目标版本）
    python tool/pre_release_check.py --formal   # 正式版发布前严格检查（从 CHANGELOG 读取目标版本）

退出码:
    0 全部通过（含仅 WARN）
    1 存在 FAIL 项
    2 参数或运行环境错误
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS_DIR = ROOT / ".github" / "scripts"
sys.path.insert(0, str(SCRIPTS_DIR))

from changelog_sections import (
    formal_version_tuple,
    has_changelog_content,
    normalize_version,
    parse_changelog_document,
    resolve_release_state,
)
from resolve_release_version import (
    allowed_pubspec_versions,
    build_number_of,
    get_existing_remote_tags,
    latest_formal,
)

# 与 android/app/build.gradle.kts 的 ABI override / F-Droid VercodeOperation 一致
ABI_CODES = (1, 2, 4)
METADATA_LANGS = ("en-US", "zh-CN")

OK, WARN, FAIL = "OK", "WARN", "FAIL"
_COLORS = {
    OK: "\033[32m",
    WARN: "\033[33m",
    FAIL: "\033[31m",
}
_RESET = "\033[0m"
_USE_COLOR = False


def _try_reconfigure_encoding():
    global _USE_COLOR
    import os
    _USE_COLOR = sys.stdout.isatty() and os.environ.get("NO_COLOR") is None
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass


class Checker:
    def __init__(self, version="", existing_tags=None, formal=False):
        self.version = version
        self.strict = bool(version) or formal
        self.existing_tags = existing_tags
        self.state = None
        self.state_error = None
        self._latest_formal = None
        self.target_version = version
        self.results = []
        self._state_loaded = False
        self._tags_error = ""
        self.tag = f"v{version}" if version else ""

    # ---- 基础工具 ----

    def run(self, *args, cwd=None, timeout=15):
        try:
            proc = subprocess.run(
                list(args),
                cwd=str(cwd or ROOT),
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=timeout,
            )
            return proc.returncode, proc.stdout, proc.stderr
        except FileNotFoundError:
            return 127, "", f"command not found: {args[0]}"
        except subprocess.TimeoutExpired:
            return 124, "", f"timeout: {' '.join(args)}"

    def record(self, status, name, message=""):
        self.results.append((status, name, message))

    def _load_tags(self):
        """读取 tag 列表，返回 (tags, error)。

        远端 tag 不可读时不能静默降级为空列表：那会把常态预览误判为准备期，
        所以这里把错误交给调用方落成一条 FAIL 报告。
        """
        if self._tags_error:
            return [], self._tags_error
        if self.existing_tags is None:
            try:
                self.existing_tags = get_existing_remote_tags(root_dir=ROOT)
            except RuntimeError as error:
                self._tags_error = f"无法获取远端 tag：{error}"
                return [], self._tags_error
        return self.existing_tags, ""

    def _read_changelog(self):
        path = ROOT / "CHANGELOG.md"
        if not path.exists():
            raise FileNotFoundError("未找到 CHANGELOG.md")
        return path.read_text(encoding="utf-8")

    def _ensure_state(self):
        if self._state_loaded:
            return self.state, self.state_error
        self._state_loaded = True
        try:
            content = self._read_changelog()
            tags, tags_error = self._load_tags()
            if tags_error:
                self.state_error = tags_error
                return None, self.state_error
            formal_tag, _ = latest_formal(tags)
            self._latest_formal = formal_tag[1:] if formal_tag else None
            self.state = resolve_release_state(content, self._latest_formal)
            if not self.version:
                self.target_version = self.state.version
                if self.strict:
                    self.version = self.state.version
                    self.tag = f"v{self.version}"
        except (ValueError, OSError) as error:
            self.state_error = str(error)
        return self.state, self.state_error

    # ---- 版本号 ----

    def check_version_format(self):
        name = "版本号格式"
        if formal_version_tuple(self.version):
            self.record(OK, name, self.version)
        else:
            self.record(FAIL, name, f"{self.version} 不是合法的 X.Y.Z 版本号")

    def check_git_repo(self):
        name = "Git 仓库"
        code, out, _ = self.run("git", "rev-parse", "--is-inside-work-tree")
        if code == 0 and out.strip() == "true":
            self.record(OK, name, "位于 git 工作树内")
            return True
        self.record(FAIL, name, "当前目录不是 git 仓库，无法继续检查")
        return False

    def check_working_tree(self):
        name = "工作区干净"
        code, out, err = self.run("git", "status", "--porcelain")
        if code != 0:
            self.record(WARN, name, f"git status 失败: {err.strip()}")
            return
        dirty = [line for line in out.splitlines() if line.strip()]
        if dirty:
            preview = "\n".join(f"    {line}" for line in dirty[:10])
            more = f"\n    ... 还有 {len(dirty) - 10} 个文件" if len(dirty) > 10 else ""
            self.record(WARN, name, f"有 {len(dirty)} 个未提交变更:\n{preview}{more}")
        else:
            self.record(OK, name, "无未提交变更")

    def check_branch(self):
        name = "当前分支"
        code, out, err = self.run("git", "branch", "--show-current")
        if code != 0:
            self.record(WARN, name, f"无法读取分支: {err.strip()}")
            return
        branch = out.strip()
        if branch in ("preview", "main"):
            self.record(OK, name, branch)
        elif branch:
            self.record(WARN, name, f"当前分支为 {branch}，发布准备建议在 preview 上执行")
        else:
            self.record(WARN, name, "处于 detached HEAD 状态，请确认在正确的 ref 上发布")

    def check_unpushed_commits(self):
        name = "未推送提交"
        code, out, err = self.run("git", "rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}")
        if code != 0:
            self.record(WARN, name, "未设置上游分支，无法判断本地是否领先 origin")
            return
        code, out, _ = self.run("git", "rev-list", "--count", "@{u}..HEAD")
        ahead = int(out.strip()) if code == 0 and out.strip().isdigit() else 0
        code, out, _ = self.run("git", "rev-list", "--count", "HEAD..@{u}")
        behind = int(out.strip()) if code == 0 and out.strip().isdigit() else 0
        if ahead > 0:
            self.record(WARN, name, f"本地领先 origin 有 {ahead} 个提交（打 tag 前记得先 push）")
        elif behind > 0:
            self.record(WARN, name, f"本地落后 origin 有 {behind} 个提交（建议先 pull）")
        else:
            self.record(OK, name, "与上游同步")

    def check_tag_not_exists(self):
        name = "tag 冲突"
        tags, error = self._load_tags()
        if error:
            self.record(FAIL, name, error)
            return
        if self.tag in tags:
            self.record(FAIL, name, f"已存在 tag {self.tag}，发布会冲突")
        else:
            self.record(OK, name, f"tag {self.tag} 尚未使用")

    def check_version_monotonic(self):
        name = "版本号递增"
        tags, error = self._load_tags()
        if error:
            self.record(FAIL, name, error)
            return
        latest_tag, latest_tuple = latest_formal(tags)
        if latest_tuple is None:
            self.record(OK, name, "仓库尚无正式 tag，将作为首个正式版本")
            return
        new_tuple = formal_version_tuple(self.version)
        if new_tuple is None:
            return
        if new_tuple > latest_tuple:
            self.record(OK, name, f"{self.version} > 上一正式版本 {latest_tag[1:]}")
        else:
            self.record(FAIL, name, f"{self.version} 应大于最新正式版本 {latest_tag[1:]}")

    # ---- 版本一致性 ----

    def check_pubspec(self):
        name = "pubspec.yaml 版本"
        pubspec = ROOT / "pubspec.yaml"
        if not pubspec.exists():
            self.record(FAIL, name, "未找到 pubspec.yaml")
            return
        m = re.search(r"^version:\s*(.+?)\s*$", pubspec.read_text(encoding="utf-8"), re.MULTILINE)
        if not m:
            self.record(FAIL, name, "未找到 version: 行")
            return
        raw = m.group(1)
        pub_name, sep, pub_build = raw.partition("+")
        expected_build = build_number_of(pub_name)

        if self.strict:
            allowed = (self.version,)
        else:
            state, error = self._ensure_state()
            if error:
                return
            allowed = allowed_pubspec_versions(
                state.mode, state.version, self._latest_formal, is_formal_channel=False
            )

        issues = []
        if pub_name not in allowed:
            expected_desc = (
                f"上一正式版 {allowed[0]} 或目标版本 {allowed[1]}"
                if len(allowed) > 1
                else allowed[0]
            )
            issues.append(f"版本名应为 {expected_desc}，实际为 {pub_name}")
        if not sep or not expected_build or pub_build != expected_build:
            issues.append(f"buildNumber 应为 {expected_build or '主*10000+次*100+修订'}，实际为 {pub_build or '缺失'}")
        if issues:
            self.record(FAIL, name, "；".join(issues))
        else:
            self.record(OK, name, f"version: {raw}")

    def check_changelog(self):
        name = "CHANGELOG.md"
        try:
            document = parse_changelog_document(self._read_changelog())
        except (OSError, ValueError) as error:
            self.record(FAIL, name, str(error))
            return
        if not document.versions:
            self.record(FAIL, name, "未找到 ## [X.Y.Z] 版本章节")
            return

        state, error = self._ensure_state()
        if error:
            self.record(FAIL, "CHANGELOG 状态", error)
            return

        if self.strict:
            if state.mode != "rc":
                self.record(FAIL, "CHANGELOG 状态", f"没有高于最新正式版 {self._latest_formal} 的新版本")
                return
            if state.version != self.version:
                self.record(FAIL, "CHANGELOG 状态", f"CHANGELOG 目标 {state.version} 与发布目标 {self.version} 不一致")
                return

        if state.mode == "rc":
            if not has_changelog_content(state.notes.content):
                self.record(FAIL, name, f"## [{state.version}] 章节为空")
                return
            label = f"[{self.version}] 有更新说明" if self.strict else f"准备期：使用 ## [{state.version}]"
            self.record(OK, name, label)
            return

        self.record(OK, name, "常态预览：使用 [Unreleased]")
        if not document.unreleased or not has_changelog_content(document.unreleased.content):
            self.record(WARN, "预览说明", "[Unreleased] 为空，本次预览将使用占位说明")

    # ---- F-Droid ----

    def check_metadata_yml(self):
        name = "F-Droid metadata/*.yml"
        ymls = list(ROOT.glob("metadata/*.yml"))
        if not ymls:
            self.record(FAIL, name, "未找到 metadata/*.yml")
            return
        base = int(build_number_of(self.target_version))
        expected_codes = [base * 10 + abi for abi in ABI_CODES]
        text = "\n".join(p.read_text(encoding="utf-8") for p in ymls)
        issues = []
        if not re.search(r"versionName:\s*['\"]?" + re.escape(self.target_version) + r"['\"]?", text):
            issues.append(f"versionName 未包含 {self.target_version}")
        for code in expected_codes:
            if f"versionCode: {code}" not in text:
                issues.append(f"缺少 versionCode: {code}")
        if issues:
            self.record(FAIL, name, "；".join(issues) + "（需更新 metadata/*.yml 的 Builds）")
        else:
            codes = ", ".join(str(code) for code in expected_codes)
            self.record(OK, name, f"versionName={self.target_version}，versionCode={codes}")

    def check_metadata_changelogs(self):
        name = "F-Droid metadata changelogs"
        base = int(build_number_of(self.target_version))
        expected = [base * 10 + abi for abi in ABI_CODES]
        missing = []
        empty = []
        for lang in METADATA_LANGS:
            for code in expected:
                p = ROOT / "metadata" / lang / "changelogs" / f"{code}.txt"
                if not p.exists():
                    missing.append(str(p.relative_to(ROOT)))
                elif p.read_text(encoding="utf-8").strip() == "":
                    empty.append(str(p.relative_to(ROOT)))
        if missing or empty:
            self.record(
                FAIL,
                name,
                "缺少文件: " + ", ".join(missing + empty)
                + "。运行 python .github/scripts/metadata_changelog.py 生成",
            )
        else:
            langs = " / ".join(METADATA_LANGS)
            codes = ", ".join(str(code) for code in expected)
            self.record(
                OK,
                name,
                f"{len(expected) * len(METADATA_LANGS)} 个文件齐全（{langs}；versionCode {codes}）",
            )

    # ---- 汇总 ----

    def run_all(self):
        if not self.check_git_repo():
            return self.report()

        if self.strict:
            if not self.version:
                self._ensure_state()
                if not self.version:
                    self.check_changelog()
                    return self.report()
            checks = [
                self.check_version_format,
                self.check_working_tree,
                self.check_branch,
                self.check_unpushed_commits,
                self.check_tag_not_exists,
                self.check_version_monotonic,
                self.check_changelog,
                self.check_pubspec,
                self.check_metadata_yml,
                self.check_metadata_changelogs,
            ]
        else:
            # 日常门禁只校验 CHANGELOG 状态、不变量与 pubspec 一致性。
            # F-Droid metadata 仅在正式版严格检查（base_ref == main）时校验，
            # 避免准备期普通 PR 因 metadata 未同步更新而集体失败。
            checks = [self.check_working_tree, self.check_changelog, self.check_pubspec]

        for fn in checks:
            fn()
        return self.report()

    def report(self):
        fails = [r for r in self.results if r[0] == FAIL]
        warns = [r for r in self.results if r[0] == WARN]
        oks = [r for r in self.results if r[0] == OK]

        print()
        print("=" * 64)
        if self.strict:
            print(f"发布前检查结果：{self.version or '未知版本'}（正式版）")
        else:
            print("发布前检查结果：PR 门禁")
        print("=" * 64)

        for status, name, message in self.results:
            color = _COLORS[status] if _USE_COLOR else ""
            reset = _RESET if _USE_COLOR else ""
            print(f"[{color}{status}{reset}] {name}")
            if message:
                for line in message.splitlines():
                    print(f"      {line}")

        print("-" * 64)
        print(f"汇总: {len(oks)} OK / {len(warns)} WARN / {len(fails)} FAIL")

        if fails:
            print()
            print("以下项未通过，请修复后再发布:")
            for _, name, message in fails:
                print(f"  - {name}: {message.splitlines()[0] if message else ''}")
            return 1
        print("✅ 检查通过（WARN 项请人工确认）。")
        return 0


def main(argv=None):
    _try_reconfigure_encoding()
    parser = argparse.ArgumentParser(
        description="Bugaoshan 发布前检查。省略版本号时运行 PR 门禁。",
    )
    parser.add_argument(
        "version",
        nargs="?",
        default="",
        help="正式版目标版本 X.Y.Z；省略则运行 PR 门禁",
    )
    parser.add_argument(
        "--formal",
        action="store_true",
        help="按 CHANGELOG 最高版本运行正式版严格检查（用于 preview -> main PR 门禁）",
    )
    args = parser.parse_args(argv)

    version = ""
    if args.version:
        if "-" in args.version:
            parser.error("预览/RC 不需要指定版本；直接运行 PR 门禁")
        try:
            version = normalize_version(args.version)
        except ValueError as error:
            print(f"错误: {error}", file=sys.stderr)
            return 2

    return Checker(version, formal=args.formal).run_all()


if __name__ == "__main__":
    sys.exit(main())
