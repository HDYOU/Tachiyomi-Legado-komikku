#!/usr/bin/env bash
#
# 把 mangaLegado/build.gradle 规范化成“不依赖宿主 version catalog、同时兼容 AGP 8/9”的形态。
#
# 背景：mangaLegado 在 HDYOU/Tachiyomi-Legado 里是独立模块，它的 build.gradle 直接写了
# yokai 的 catalog 访问器：
#     kotlinx.versions.kotlin.version     -> yokai 只此一家的 gradle/kotlinx.versions.toml
#     kotlinx.reflect / kotlinx.bundles.coroutines / kotlinx.serialization.*
#     libs.bundles.js.engine / libs.okhttp.core / libs.rxjava / libs.jsoup / libs.junrar
#     androidx.bundles.lifecycle
# 这些在 mihon / komikku / TachiyomiSY / TachiyomiS97 的 catalog 里要么不存在，要么名字不同，
# 于是 include 进去就报：
#     Could not get unknown property 'kotlinx' for object of type DefaultExtraPropertiesExtension
#     No such property: androidx for class: LibrariesForAndroidx$BundleAccessors
#
# 做法：把所有 catalog 表达式换成写死的 maven 坐标（compileOnly 的版本只影响编译期，
# 运行时由宿主 app 提供，所以固定一个偏新的版本是安全的）。
#
# 顺带处理 AGP 9 的 DSL 移除项（mihon / komikku / TachiyomiSY 都已是 AGP 9）：
#     compileSdkVersion N  -> 删掉，统一在 android{} 顶部写 compileSdk = <探测值>
#     minSdkVersion/targetSdkVersion -> minSdk/targetSdk
#     lintOptions -> lint
#     kotlinOptions{} -> AGP 9 里删掉（jvmTarget 由 AGP 统一，跟随 compileOptions）
#     ndk{abiFilters} -> 删掉（library 不需要限制 ABI，否则会连带限制宿主的打包）

set -u

f="mangaLegado/build.gradle"
[ -f "$f" ] || { echo "[002] 跳过: 没有 $f"; exit 0; }

gwf="gradle/wrapper/gradle-wrapper.properties"
gw=$(grep -o 'gradle-[0-9][0-9.]*' "$gwf" 2>/dev/null | head -n 1 | cut -d- -f2)
major=${gw%%.*}
case "$major" in ''|*[!0-9]*) major=8 ;; esac
echo "[002] 上游 Gradle wrapper: ${gw:-未知} (major=$major)"

CSDK="${LEGADO_COMPILE_SDK:-}"
if [ -z "$CSDK" ]; then
    for g in app/build.gradle.kts app/build.gradle; do
        [ -f "$g" ] || continue
        CSDK=$(grep -oE 'compileSdk[[:space:]]*=[[:space:]]*[0-9]+' "$g" | grep -oE '[0-9]+$' | head -n 1)
        [ -n "$CSDK" ] && break
    done
fi
if [ -z "$CSDK" ] && [ -f gradle/libs.versions.toml ]; then
    CSDK=$(grep -hoE '^[[:space:]]*(compileSdk|androidCompileSdk)[^=]*=[[:space:]]*"?[0-9]+"?' gradle/libs.versions.toml 2>/dev/null \
            | grep -oE '[0-9]+' | tail -n 1)
fi
if [ -z "$CSDK" ]; then
    CSDK=$(grep -rhoE 'COMPILE_SDK[^=]*=[[:space:]]*[0-9]+' buildSrc gradle/build-logic 2>/dev/null \
            | grep -oE '[0-9]+$' | head -n 1)
fi
[ -z "$CSDK" ] && CSDK=34
echo "[002] mangaLegado 的 compileSdk 兜底值: $CSDK"

python3 - "$f" "$major" "$CSDK" <<'PY'
import re, sys

path, major, csdk = sys.argv[1], int(sys.argv[2]), sys.argv[3]
src = open(path, encoding='utf-8').read()
orig = src
log = []

def drop_block(text, header_pat, note):
    """删掉从 header 起的一整个 { } 块（花括号计数）。"""
    global src
    m = re.search(header_pat, text)
    if not m:
        return
    i = text.index('{', m.end() - 1 if text[m.end()-1:m.end()] == '{' else m.end())
    depth, j = 0, i
    while j < len(text):
        if text[j] == '{':
            depth += 1
        elif text[j] == '}':
            depth -= 1
            if depth == 0:
                break
        j += 1
    new = text[:m.start()] + text[j+1:]
    n = 1 if new != text else 0
    src = new
    if n:
        log.append(f'  {note}: 1 处')

def sub(pat, rep, note, flags=0, count=0):
    global src
    new, n = re.subn(pat, rep, src, count=count, flags=flags)
    if n:
        src = new
        log.append(f'  {note}: {n} 处')

# ---------- 1. catalog 访问器 -> 写死坐标 ----------
sub(r'\$\{kotlinx\.versions\.kotlin(?:\.version)?\}', '2.0.20', 'kotlin_version 占位')
sub(r'\$\{compose\.versions\.compiler\}', '1.5.7', 'compose 占位')

sub(r'compileOnly\(\s*kotlinx\.reflect\s*\)',
    'compileOnly("org.jetbrains.kotlin:kotlin-reflect:2.0.20")', 'kotlinx.reflect')
sub(r'compileOnly\(\s*kotlinx\.bundles\.coroutines\s*\)',
    'compileOnly("org.jetbrains.kotlinx:kotlinx-coroutines-core:1.7.3")\n'
    '    compileOnly("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3")',
    'kotlinx.bundles.coroutines')
# 长串优先：.json.okio 必须先于 .json
sub(r'kotlinx\.serialization\.json\.okio',
    '"org.jetbrains.kotlinx:kotlinx-serialization-json-okio:1.6.3"', 'serialization.json.okio')
sub(r'kotlinx\.serialization\.protobuf',
    '"org.jetbrains.kotlinx:kotlinx-serialization-protobuf:1.6.3"', 'serialization.protobuf')
sub(r'kotlinx\.serialization\.json\b',
    '"org.jetbrains.kotlinx:kotlinx-serialization-json:1.6.3"', 'serialization.json')

sub(r'libs\.bundles\.js\.engine|libs\.quickjs\.android',
    '"app.cash.quickjs:quickjs-android:0.9.2"', 'js engine')
sub(r'libs\.okhttp\.core|libs\.okhttp\b',
    '"com.squareup.okhttp3:okhttp:4.12.0"', 'okhttp')
sub(r'libs\.rxjava', '"io.reactivex:rxjava:1.3.8"', 'rxjava')
sub(r'libs\.jsoup', '"org.jsoup:jsoup:1.18.3"', 'jsoup')
sub(r'libs\.junrar', '"com.github.junrar:junrar:7.5.5"', 'junrar')
sub(r'libs\.material', '"com.google.android.material:material:1.12.0"', 'material')

androidx_block = '\n'.join('    compileOnly("%s")' % c for c in [
    'androidx.core:core-ktx:1.13.1',
    'androidx.appcompat:appcompat:1.7.0',
    'androidx.activity:activity-ktx:1.9.3',
    'androidx.fragment:fragment-ktx:1.8.5',
    'androidx.preference:preference-ktx:1.2.1',
    'androidx.constraintlayout:constraintlayout:2.2.0',
    'androidx.recyclerview:recyclerview:1.3.2',
    'androidx.lifecycle:lifecycle-runtime-ktx:2.8.7',
    'androidx.lifecycle:lifecycle-viewmodel-ktx:2.8.7',
    'androidx.lifecycle:lifecycle-process:2.8.7',
    'androidx.webkit:webkit:1.12.1',
    'androidx.viewpager2:viewpager2:1.1.0',
    'androidx.swiperefreshlayout:swiperefreshlayout:1.1.0',
    'androidx.multidex:multidex:2.0.1',
    'androidx.documentfile:documentfile:1.0.1',
])
# 老版本 androidx 的显式行删掉（上面的 block 已用新版本覆盖，避免同坐标双版本）
for pat, note in [
    (r'^.*core-ktx:1\.8\.0.*\n', 'core-ktx:1.8.0'),
    (r'^.*appcompat:1\.4\.2.*\n', 'appcompat:1.4.2'),
    (r'^.*activity-ktx:1\.4\.0.*\n', 'activity-ktx:1.4.0'),
    (r'^.*fragment-ktx:1\.4\.1.*\n', 'fragment-ktx:1.4.1'),
    (r'^.*viewpager2:1\.0\.0.*\n', 'viewpager2:1.0.0'),
    (r'^.*webkit:1\.4\.0.*\n', 'webkit:1.4.0'),
    (r'^.*preference-ktx:1\.2\.0.*\n', 'preference-ktx:1.2.0'),
    (r'^.*constraintlayout:constraintlayout:2\.1\.4.*\n', 'constraintlayout:2.1.4'),
    (r'^.*swiperefreshlayout:swiperefreshlayout:1\.1\.0.*\n', 'swiperefreshlayout:1.1.0'),
]:
    sub(pat, '', '删除旧行 ' + note, flags=re.M)

sub(r'compileOnly\(\s*androidx\.bundles\.\w+\s*\)', androidx_block, 'androidx bundle')

# CI 里不需要把 library 发到 mavenLocal；而它挂着 build.finalizedBy，一旦有人跑 build
# 就会因为写死的 aar 文件名不匹配而失败。
sub(r'(?m)^[ \t]*build\.finalizedBy[ \t]+publishToMavenLocal[ \t]*$',
    '// [002] 已禁用: build.finalizedBy publishToMavenLocal（CI 不需要发布到 mavenLocal）',
    '注释 publishToMavenLocal')
# archivesBaseName 在 AGP 9 已随 BasePluginConvention 移除
sub(r'(?m)^[ \t]*setProperty\("archivesBaseName".*$',
    '        // [002] 已删: setProperty("archivesBaseName", ...) —— AGP 9 已移除该 convention',
    '删 archivesBaseName')


# library 不该带 signingConfigs：它的 storeFile 写的是 rootProject.file("test.jks")，
# 在 org.gradle.isolated-projects=true 的上游（mihon / TachiyomiSY）会直接失败：
#   Project ':mangaLegado' cannot access 'Project.file' functionality on another project ':'
# 而且 library 本来不签名（签名只对最终 apk 有意义）。
drop_block(src, r'(?m)^[ \t]*signingConfigs[ \t]*\{', '删 signingConfigs 块（isolated-projects 下的跨项目访问）')
sub(r'(?m)^[ \t]*signingConfig[ \t]+signingConfigs\.[A-Za-z_]+[ \t]*$',
    '        // [002] 已删: signingConfig（library 不签名）', '删 buildTypes 里的 signingConfig 引用')

# mangaLegado 的源码按 OkHttp 4 的 API 写（Response.body 非空），而 mihon/komikku/S97
# 的 catalog 已是 OkHttp 5（body 变成 ResponseBody?）。把编译期版本钉死在 4.12.0，
# 避免宿主把它对齐到 5.x 后源码全部报 "Only safe (?.) ... on a nullable receiver"。
if 'resolutionStrategy.force' not in src:
    src += '''
// [002] 编译期固定 OkHttp 4.x（源码按 4 的 API 写；运行时仍由宿主 app 的 5.x 提供）
configurations.configureEach { c ->
    c.resolutionStrategy.force "com.squareup.okhttp3:okhttp:4.12.0"
}
'''
    log.append('  追加 force okhttp 4.12.0: 1 处')

# ---------- 2. AGP 9 的 DSL 兼容 ----------
sub(r'\n[ \t]*ndk\s*\{[^}]*\}', '', '删 ndk.abiFilters 块')
sub(r'\bminSdkVersion\b', 'minSdk', 'minSdkVersion -> minSdk')
sub(r'\btargetSdkVersion\b', 'targetSdk', 'targetSdkVersion -> targetSdk')
sub(r'\blintOptions\s*\{', 'lint {', 'lintOptions -> lint')

sub(r'\n[ \t]*compileSdkVersion[ \t]+[0-9]+[ \t]*(?=\n)', '', '删除 compileSdkVersion 行')
if not re.search(r'^[ \t]*compileSdk[ \t]*=', src, flags=re.M):
    sub(r'(?m)^(android\s*\{[ \t]*\n)', r'\1    compileSdk = %s\n' % csdk, '插入 compileSdk')

if major >= 9:
    sub(r'\n[ \t]*kotlinOptions\s*\{[^}]*\}', '', 'AGP9: 删 kotlinOptions 块（jvmTarget 跟随 compileOptions）')

open(path, 'w', encoding='utf-8').write(src)
print('[002] 改动明细:')
print('\n'.join(log) if log else '  (无改动)')

left = [l.strip() for l in src.splitlines()
        if re.search(r'\b(libs|kotlinx|compose)\.\w', l) and not l.strip().startswith('//')]
if left:
    print('[002] ⚠ 仍有未替换的 catalog 表达式（宿主 catalog 缺这些别名就会失败）:')
    for l in left[:20]:
        print('    ' + l)
else:
    print('[002] ✓ 已无 catalog 表达式残留')
PY

echo "[002] 结果预览（关键行）:"
grep -nE 'compileSdk|minSdk|targetSdk|lint \{|kotlinOptions|namespace' "$f" | head -n 20
exit 0
