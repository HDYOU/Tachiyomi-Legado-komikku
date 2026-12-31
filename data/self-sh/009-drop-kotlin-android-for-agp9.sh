#!/usr/bin/env bash
#
# AGP 9.0 起 Kotlin 支持内置，apply org.jetbrains.kotlin.android 会被拒绝：
#   > ⛔ The 'org.jetbrains.kotlin.android' plugin is no longer required for
#     Kotlin support since AGP 9.0.
#     Solution: Remove the 'org.jetbrains.kotlin.android' plugin from this
#     project's build file: mangaLegado/build.gradle.
#
# mangaLegado 是 HDYOU/Tachiyomi-Legado 里的独立模块，build.gradle 仍按老写法
# apply 这个插件，所以一 inclusion 进 mihon / komikku / TachiyomiSY（都已是 AGP 9）
# 就配置失败。
#
# 判据用 Gradle 主版本：AGP 9 必然要求 Gradle 9+，反过来 Gradle 8 的上游
# （yokai 8.14.4 / TachiyomiS97 8.14.4）绝不能删，否则 mangaLegado 的 Kotlin
# 源码没人编译。
#
# 用 POSIX sh 写（run-self-script.sh 是 sh file 执行）。

f="mangaLegado/build.gradle"
gwf="gradle/wrapper/gradle-wrapper.properties"

[ -f "$f" ] || { echo "[009] 跳过: 没有 $f"; exit 0; }
[ -f "$gwf" ] || { echo "[009] 跳过: 没有 $gwf"; exit 0; }

gw=$(grep -o 'gradle-[0-9][0-9.]*' "$gwf" | head -n 1 | cut -d- -f2)
major=${gw%%.*}
echo "[009] 上游 Gradle wrapper: $gw (major=$major)"

if [ -z "$major" ]; then
    echo "[009] 跳过: 解析不到 Gradle 版本"
    exit 0
fi
if [ "$major" -lt 9 ]; then
    echo "[009] 跳过: Gradle $gw < 9, 仍需要 org.jetbrains.kotlin.android"
    exit 0
fi

before=$(grep -c 'org\.jetbrains\.kotlin\.android\|kotlin("android")\|kotlin(.android.)' "$f")

# kts:  id("org.jetbrains.kotlin.android")
sed -i 's/^[[:space:]]*id[[:space:]]*([[:space:]]*"org\.jetbrains\.kotlin\.android"[[:space:]]*)[[:space:]]*$//' "$f"
# groovy: id 'org.jetbrains.kotlin.android'
sed -i "s/^[[:space:]]*id[[:space:]]*([[:space:]]*'org\.jetbrains\.kotlin\.android'[[:space:]]*)[[:space:]]*\$//" "$f"
# groovy: apply plugin: 'org.jetbrains.kotlin.android'
sed -i "s/^[[:space:]]*apply[[:space:]]*plugin[[:space:]]*:[[:space:]]*['\"]org\.jetbrains\.kotlin\.android['\"][[:space:]]*\$//" "$f"
# kts shorthand: kotlin("android")
sed -i 's/^[[:space:]]*kotlin([[:space:]]*"android"[[:space:]]*)[[:space:]]*$//' "$f"

after=$(grep -c 'org\.jetbrains\.kotlin\.android\|kotlin("android")' "$f")
echo "[009] 命中 $before 处, 剩余 $after 处 (Gradle $gw 下已移除 kotlin.android 插件)"
exit 0
