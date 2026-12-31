#!/bin/sh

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

for file_path in ${files_list[*]}; do
    echo "file_path: $file_path"
    test -f "$file_path" && sed -i '/firebase/d' "$file_path"
    test -f "$file_path" && sed -i '/Firebase/d' "$file_path"
done

exit 0