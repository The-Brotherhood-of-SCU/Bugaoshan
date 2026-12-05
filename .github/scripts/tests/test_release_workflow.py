import unittest
from pathlib import Path


REPOSITORY_ROOT = Path(__file__).resolve().parents[3]


class ReleaseWorkflowTest(unittest.TestCase):
    def test_macos_download_points_to_shared_app_store_listing(self):
        release_body = (
            REPOSITORY_ROOT / ".github/scripts/release_body.py"
        ).read_text(encoding="utf-8")

        self.assertIn(
            "https://apps.apple.com/app/id6813305962",
            release_body,
        )
        self.assertNotIn("macos_arm64.dmg", release_body)

    def test_release_has_no_macos_job_secrets_or_wait(self):
        workflow = (REPOSITORY_ROOT / ".github/workflows/release.yml").read_text()
        for removed in ["build-macos", "MACOS_SIGN", "macos-release", "macos-signing", "*.dmg"]:
            self.assertNotIn(removed, workflow)
        body = (REPOSITORY_ROOT / ".github/scripts/release_body.py").read_text()
        self.assertIn("https://github.com/wjlfish/Bugaoshan-macos/releases", body)

    def test_ios_download_points_to_app_store(self):
        release_body = (
            REPOSITORY_ROOT / ".github/scripts/release_body.py"
        ).read_text(encoding="utf-8")

        self.assertIn(
            "- iOS: [App Store](https://apps.apple.com/app/id6813305962)",
            release_body,
        )
        self.assertNotIn("ios_unsigned.ipa", release_body)

    def test_tag_pushes_do_not_trigger_release(self):
        workflow = (
            REPOSITORY_ROOT / ".github/workflows/release.yml"
        ).read_text(encoding="utf-8")

        self.assertNotIn("tags:", workflow)
        self.assertNotIn("v*.*.*", workflow)
        self.assertIn("  workflow_dispatch:", workflow)

    def test_formal_release_runs_consistency_check_before_tagging(self):
        workflow = (
            REPOSITORY_ROOT / ".github/workflows/release.yml"
        ).read_text(encoding="utf-8")

        self.assertIn("Verify Formal Release Consistency", workflow)
        self.assertIn(
            'run: python3 tool/pre_release_check.py "${{ steps.resolve.outputs.version_name }}"',
            workflow,
        )
        # 只覆盖 main 的正式版流程。
        self.assertIn(
            "steps.resolve.outputs.should_release == 'true' && steps.resolve.outputs.is_prerelease == 'false'",
            workflow,
        )

    def test_linux_artifact_is_built_downloaded_and_required(self):
        workflow = (REPOSITORY_ROOT / ".github/workflows/release.yml").read_text(
            encoding="utf-8"
        )
        prepare_script = (
            REPOSITORY_ROOT / ".github/scripts/release_prepare.py"
        ).read_text(encoding="utf-8")
        release_body = (
            REPOSITORY_ROOT / ".github/scripts/release_body.py"
        ).read_text(encoding="utf-8")

        self.assertIn(
            "  build-linux:\n    name: Linux Build\n    needs: resolve-metadata",
            workflow,
        )
        self.assertIn(
            "    uses: ./.github/workflows/build-linux.yml",
            workflow,
        )
        self.assertIn(
            "      build_name: ${{ needs.resolve-metadata.outputs.build_version }}",
            workflow,
        )
        self.assertIn(
            "needs: [resolve-metadata, build-android, build-windows, build-linux]",
            workflow,
        )
        self.assertIn("name: linux-release", workflow)
        self.assertIn("path: linux-release", workflow)
        self.assertIn("bugaoshan_*.tar.gz", workflow)

        # 发布正文固定提供 Linux 链接，因此制品缺失必须令准备步骤失败，
        # 不能静默跳过后继续发布一个失效链接。
        self.assertNotIn("if os.path.exists(linux_src)", prepare_script)
        self.assertNotIn("Skipped linux artifact", prepare_script)
        self.assertIn("linux-release.tar.gz", prepare_script)
        self.assertIn("bugaoshan_{version}_linux_x64.tar.gz", release_body)

    def test_android_from_source_inappwebview_only_on_formal_release(self):
        release_workflow = (
            REPOSITORY_ROOT / ".github/workflows/release.yml"
        ).read_text(encoding="utf-8")
        android_workflow = (
            REPOSITORY_ROOT / ".github/workflows/build-android.yml"
        ).read_text(encoding="utf-8")

        self.assertIn(
            "from_source_inappwebview: ${{ needs.resolve-metadata.outputs.channel == 'formal' }}",
            release_workflow,
        )
        self.assertIn("from_source_inappwebview:", android_workflow)
        self.assertIn("default: false", android_workflow)
        self.assertIn(
            "FLUTTER_INAPPWEBVIEW_ANDROID_FROM_SOURCE: ${{ inputs.from_source_inappwebview == true && '1' || '0' }}",
            android_workflow,
        )


if __name__ == "__main__":
    unittest.main()
