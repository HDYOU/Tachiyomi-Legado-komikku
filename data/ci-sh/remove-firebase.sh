#!/usr/bin/env bash

# 出错退出
# set -e

export HOME="$(
    cd "$(dirname "$0")"/..
    pwd
)"

ls /bin/sh -al 

echo "run path: $PWD"

# 注意：不要删 gradle/libs.versions.toml / gradle/sy.versions.toml 里的 firebase 条目。
# 有些上游（komikku 的 telemetry 模块）真的用 libs.firebase.bom 声明依赖，把 catalog
# 别名删掉会变成 "Unresolved reference 'firebase'"，而该模块的 build.gradle.kts 不在本
# 脚本的白名单里，行删不掉。依赖坐标的排除由 data/init-d/00-exclude-google.init.gradle
# 在依赖图层面做（且现在不再排除 firebase 组）。
files_list=("build.gradle.kts" "CONTRIBUTING.md" 
    "app/src/main/java/exh/log/CrashlyticsPrinter.kt" 
    "app/src/main/java/eu/kanade/tachiyomi/crash/GlobalExceptionHandler.kt" 
    "app/build.gradle.kts" 
    "app/src/main/java/eu/kanade/tachiyomi/App.kt" 
    "app/src/main/java/eu/kanade/tachiyomi/ui/main/MainActivity.kt" 
    "app/proguard-rules.pro" 
    "app/src/main/java/eu/kanade/tachiyomi/ui/setting/SettingsAdvancedController.kt" 
)

# crashlytics 的 buildTypes 配置块在删掉插件后会变成悬空引用（mihon 的
# app/build.gradle.kts:111 configure<CrashlyticsExtension> {...}），整块删掉。
if command -v python3 >/dev/null 2>&1; then
python3 - <<'PYEOF'
import re, os

KEYS = [r'configure\s*<\s*CrashlyticsExtension\s*>', r'(?m)^[ \t]*crashlytics\s*\{']

def drop(text, key):
    total = 0
    while True:
        m = re.search(key, text)
        if not m:
            break
        i = text.find('{', m.end())
        if i < 0:
            break
        depth, j = 0, i
        while j < len(text):
            if text[j] == '{':
                depth += 1
            elif text[j] == '}':
                depth -= 1
                if depth == 0:
                    break
            j += 1
        # 顺带吃掉该行剩余部分（到换行）
        k = text.find('\n', j)
        k = len(text) if k < 0 else k
        text = text[:m.start()] + text[k:]
        total += 1
    return text, total

for root, dirs, files in os.walk('.'):
    if '.git' in root or '/build' in root:
        continue
    for f in files:
        if not f.endswith(('.kts', '.gradle')):
            continue
        fp = os.path.join(root, f)
        try:
            s = open(fp, encoding='utf-8').read()
        except Exception:
            continue
        if 'CrashlyticsExtension' not in s and 'crashlytics' not in s:
            continue
        orig = s
        for key in KEYS:
            s, n = drop(s, key)
        if s != orig:
            open(fp, 'w', encoding='utf-8').write(s)
            print('[remove-firebase] 清理 crashlytics 块:', fp)
PYEOF
fi

for file_path in ${files_list[*]}; do
    echo "file_path: $file_path"
    test -f "$file_path" && sed -i '/firebase/d' "$file_path"
    test -f "$file_path" && sed -i '/Firebase/d' "$file_path"
    test -f "$file_path" && sed -i '/CrashlyticsPrinter/d' "$file_path"
done

exit 0
