#!/usr/bin/env bash
# NagramZ branding override.
#
# Branding is applied at build time instead of being committed as a diff on
# upstream-owned files. Upstream renames its own product regularly, and every
# committed branding change turns into a rebase conflict during upstream sync.
# Applying the brand here keeps the sync conflicts limited to README.md.
set -euo pipefail

BRAND="NagramZ"
cd "$(dirname "$0")/.."

# 1. Application label: launcher name and app name shown in the UI.
label_count=0
while IFS= read -r file; do
    sed -i "s|<string name=\"AppName\">[^<]*</string>|<string name=\"AppName\">${BRAND}</string>|" "$file"
    label_count=$((label_count + 1))
done < <(find TMessagesProj/src/main/res -name 'strings.xml')

if [ "$label_count" -eq 0 ]; then
    echo "::error::No strings.xml found, NagramZ branding was not applied" >&2
    exit 1
fi

if ! grep -q "<string name=\"AppName\">${BRAND}</string>" TMessagesProj/src/main/res/values/strings.xml; then
    echo "::error::AppName label was not applied, refusing to build an unbranded APK" >&2
    exit 1
fi

# 2. APK output file name.
sed -i "s|String gramName = '[^']*'|String gramName = '${BRAND}'|" TMessagesProj/build.gradle

# 3. Gradle project name.
sed -i "s|rootProject.name = .*|rootProject.name = \"${BRAND}\"|" settings.gradle

# 4. In-app splash overlay (upstream NiagramSplashScreenView).
# Upstream draws its own launcher icon (icon_9_launcher) and title ("Niagram")
# on top of our system splash, so the logo visibly swaps to the upstream icon
# for ~0.9s on every launch. Patch the upstream-owned file at build time so
# the repo stays conflict-free during upstream sync.
SPLASH_VIEW="TMessagesProj/src/main/java/top/nkbe/niagram/ui/components/NiagramSplashScreenView.java"
if [ -f "$SPLASH_VIEW" ]; then
    sed -i \
        -e 's|R\.mipmap\.icon_9_launcher|R.mipmap.ic_launcher_nagram_round|g' \
        -e 's|R\.mipmap\.ic_launcher\b|R.mipmap.ic_launcher_nagram|g' \
        -e 's|titleView\.setText("Niagram")|titleView.setText(R.string.AppName)|' \
        "$SPLASH_VIEW"

    if ! grep -q 'R\.mipmap\.ic_launcher_nagram_round' "$SPLASH_VIEW"; then
        echo "::error::Splash icon override was not applied to NiagramSplashScreenView" >&2
        exit 1
    fi
    if ! grep -q 'titleView\.setText(R\.string\.AppName)' "$SPLASH_VIEW"; then
        echo "::error::Splash title branding was not applied to NiagramSplashScreenView" >&2
        exit 1
    fi
else
    echo "::error::NiagramSplashScreenView.java not found; splash branding cannot be applied" >&2
    exit 1
fi

echo "Applied ${BRAND} branding to ${label_count} resource files and splash overlay"
