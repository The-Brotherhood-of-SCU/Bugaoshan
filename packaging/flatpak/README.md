# Flatpak packaging

Install [flatpak-flutter](https://github.com/TheAppgineer/flatpak-flutter) on
`PATH`. Run the preparation script from the repository root.

```sh
manifest=$(python3 packaging/flatpak/prepare.py)
```

The script builds the manifest from the current Git commit and its Flutter
version in `.github/actions/setup/action.yml`. It reads the app's dependencies
from that commit's `pubspec.lock`. It saves a snapshot of the commit alongside
the offline manifest under `build/flatpak/`, which Git ignores, and prints the
manifest path. Run it again when switching commits or changing the packaging
template.

Build and install from the generated manifest directory.

```sh
cd "$(dirname "$manifest")"
flatpak run org.flatpak.Builder \
  --user --install --force-clean --sandbox \
  --install-deps-from=flathub \
  build io.github.the_brotherhood_of_scu.bugaoshan.yml
```

The manifest builds only the Flutter application; Linux has no in-app WebView,
so no WPE WebKit stack is built or linked. `foreign.json` supplies the offline
sqlite3 native asset.
