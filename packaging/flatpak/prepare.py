#!/usr/bin/env python3

import re
import shutil
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory


def main():
    packaging = Path(__file__).resolve().parent
    repo = packaging.parents[1]
    build_dir = repo / "build" / "flatpak"
    manifest_name = "flatpak-flutter.yml"
    app_id = "io.github.the_brotherhood_of_scu.bugaoshan"
    generated_manifest = f"{app_id}.yml"

    commit = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=repo, text=True
    ).strip()
    ci_setup = subprocess.check_output(
        ["git", "show", f"{commit}:.github/actions/setup/action.yml"],
        cwd=repo,
        text=True,
    )
    version = re.search(
        r"""^\s*flutter-version:[ \t]*["']?(\d+\.\d+\.\d+(?:-[\w.-]+)?)["']?[ \t]*(?:#.*)?$""",
        ci_setup,
        re.MULTILINE,
    )
    if version is None:
        raise SystemExit("Set an exact Flutter version in .github/actions/setup/action.yml")

    generator = shutil.which("flatpak-flutter")
    if generator is None:
        raise SystemExit("Install flatpak-flutter and put it on PATH")

    manifest = (packaging / manifest_name).read_text(encoding="utf-8")
    manifest = manifest.replace("@APP_COMMIT@", commit)
    manifest = manifest.replace("@FLUTTER_VERSION@", version[1])

    build_dir.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix=f".{commit[:8]}-", dir=build_dir) as directory:
        staging = Path(directory)
        # Flatpak Builder's sandbox requires local sources inside the manifest directory.
        source_repo = staging / "source.git"
        subprocess.run(
            ["git", "init", "--bare", "--quiet", "--initial-branch=flatpak", source_repo],
            check=True,
        )
        subprocess.run(
            [
                "git", "-C", source_repo, "fetch", "--quiet", "--no-tags", "--depth=1",
                repo.as_uri(), f"{commit}:refs/heads/flatpak",
            ],
            check=True,
        )
        for filename in (
            "foreign.json",
            "bugaoshan-512.png",
            f"{app_id}.desktop",
            f"{app_id}.metainfo.xml",
        ):
            shutil.copyfile(packaging / filename, staging / filename)
        (staging / manifest_name).write_text(manifest, encoding="utf-8")
        subprocess.run([generator, manifest_name], cwd=staging, stdout=sys.stderr, check=True)
        if not (staging / generated_manifest).is_file():
            raise SystemExit("flatpak-flutter did not generate the offline manifest")

        output = build_dir / staging.name[1:]
        staging.rename(output)
    print(output / generated_manifest)


if __name__ == "__main__":
    main()
