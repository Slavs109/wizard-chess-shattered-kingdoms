#!/usr/bin/env bash
# Installs Godot 4.3, its export templates and editor settings on the CI runner.
set -euo pipefail
base=https://github.com/godotengine/godot-builds/releases/download/4.3-stable
tmp="$(mktemp -d)"
cd "$tmp"
curl -fsSL --retry 3 -O "$base/SHA512-SUMS.txt"
for f in Godot_v4.3-stable_linux.x86_64.zip Godot_v4.3-stable_export_templates.tpz; do
  curl -fsSL --retry 3 -O "$base/$f"
  grep " $f\$" SHA512-SUMS.txt | sha512sum -c -
done
mkdir -p "$HOME/godot" ~/.local/share/godot/export_templates ~/.android ~/.config/godot
unzip -q Godot_v4.3-stable_linux.x86_64.zip -d "$HOME/godot"
unzip -q Godot_v4.3-stable_export_templates.tpz
mv templates ~/.local/share/godot/export_templates/4.3.stable
echo "$HOME/godot" >> "$GITHUB_PATH"
# Throwaway key. The shared workflow re-signs with the release key when its secrets are set.
[[ -f ~/.android/debug.keystore ]] || keytool -genkeypair -keystore ~/.android/debug.keystore -storepass android \
  -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
cat > ~/.config/godot/editor_settings-4.3.tres <<S
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/debug_keystore = "$HOME/.android/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
S
# Export as a real release build. The throwaway key is only a placeholder for signing below.
{
  echo "GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$HOME/.android/debug.keystore"
  echo "GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey"
  echo "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android"
} >> "$GITHUB_ENV"
