# Tachiyomi-Legado-komikku

`HDYOU/Tachiyomi-Legado-yokai` 的同源副本：除本 README 外，代码与该仓库逐字节一致，
CI 工作流、`data/init-d/*.init.gradle`、`data/conf/`、`data/self-sh/`、签名文件全部相同。

- 目标应用：**Komikku**
- 上游代码仓库：`komikku-app/komikku`（variable `CLONE_REPOSITORY`）
- 上游发布仓库：`komikku-app/komikku-preview`（variable `API_REPO`）
- 同步基线：`yokai@6ab9eb9`

## actions variables
- app_name: Komikku
- clone_repository: komikku-app/komikku
- api_repo: komikku-app/komikku-preview
- AI_BASE_URL: https://index-translate.bilibili.com/v1
- AI_MODEL: Index-Translate-2B

## actions secrets variables
- MY_TOKEN: （用于 `Get Runner number`，避免匿名调用 api.github.com 被限流）
- AI_API_KEY: （Release 说明中文翻译用）

## 工具链版本与产物命名

- `build-tools` / JDK / Java 发行版 一律从上游仓库自己的 CI 解析（`Detect upstream versions` 步骤）：
  `build-tools;X` 取自上游 `.github/workflows/*.yml`，JDK 取自 `java: X` / `distro: X`。
  解析不到直接失败，不保留写死的兜底版本。
  解析不到时兜底为 `35.0.0` / `21` / `temurin`，并在日志里打 warning。
- APK 版本名取自上游 `app/build.gradle.kts` 的 `val _versionName`，
  产物命名为 `APP_NAME-<versionName>-r<tag号>.apk`，例如 `Yokai-1.10.3-r6437.apk`
  （tag 号来自上游最新 release 标签；解析不到上游版本时退化为 `Yokai-r6437.apk`）。
- Gradle 缓存：`gradle/actions/setup-gradle` 开读写 + 自动清理，
  外加一条 `actions/cache` 缓存 wrapper 发行版与 modules-2。

## Release 说明翻译

`Translate release notes (AI)` 步骤把提交标题翻成中文，写进 release 的「变更（中文）」段。
配置：

- secret `AI_API_KEY`
- variable `AI_BASE_URL`（当前：`https://index-translate.bilibili.com/v1`）
- variable `AI_MODEL`（当前：`Index-Translate-2B`）
- 可选 variable `AI_PROVIDER`

未配置或调用失败时保留英文原文，不影响构建。

## gradle init scripts

`data/init-d/*.init.gradle` 会在构建前由 `Install Gradle Init Scripts` 步骤
拷贝到 `$GRADLE_USER_HOME/init.d/`，由 Gradle 自己加载。
一个脚本一个文件，尽量在构建层解决，而不是 sed 改上游代码。

| 文件 | 替代的旧实现 | 做的事 |
| --- | --- | --- |
| `00-exclude-google.init.gradle` | `ci-sh/remove-firebase.sh`、`ci-sh/remove-gms.sh`、`self-sh/001` 中"删依赖行"部分 | 用 configuration.exclude 排除 firebase / gms 依赖 |
| `10-include-legado.init.gradle` | `ci-sh/append-Legado-lib.sh` | include `:mangaLegado`、注入 app 依赖、关库混淆、追加 proguard |
| `20-signing.init.gradle` | `ci-sh/write-signing-conf.sh` | 用 AGP API 建 `keyStore` 签名配置并绑定到 buildTypes |
| `30-r8-off.init.gradle` | workflow 里的 `Remove R8` | 关闭 minify / shrinkResources（受 `IS_REMOVE_R8` 控制） |
| `40-format-kotlin-off.init.gradle` | `self-sh/000-test.sh` | 禁用 kotlinter 的 `formatKotlin*` 任务 |
| `60-skip-check-tasks.init.gradle` | 无（新增） | 打包时跳过 lint / 单测 / 依赖校验等检查任务，`validateSigning` 保留 |
| `70-task-timing.init.gradle` | 无（新增） | 把每个任务的耗时打进 CI 日志（`[task-time] :app:xxx 1234ms`），失败任务必打 |
| `50-legado-version-align.init.gradle` | `ci-sh/replace-Legado-lib-version.sh`、`self-sh/002` 中"写死版本号"部分 | 从 yokai 版本目录读版本，把 `:mangaLegado` 的 compileOnly 版本对齐到 app 运行时版本；并修 `org.jetbrains:annotations` 的 compile/runtime 一致性解析冲突 |

开关：下列环境变量置 `false` 即可停用对应脚本，无需删文件。

- `LEGADO_INIT_EXCLUDE_GOOGLE`
- `LEGADO_INIT_APPEND`
- `LEGADO_INIT_SIGNING`（另可配 `KEYSTORE_PATH` / `KEY_ALIAS` / `KEY_STORE_PASSWORD` / `KEY_PASSWORD`）
- `IS_REMOVE_R8`（`true` 才生效）
- `LEGADO_INIT_FORMAT_KOTLIN_OFF`
- `LEGADO_INIT_VERSION_ALIGN`（另可配 `LEGADO_ALIGN_PROJECT`，默认 `:mangaLegado`）
- `LEGADO_ANNOTATIONS_MODE`（`rewrite` 默认 / `exclude` / `off`，另可配 `LEGADO_ANNOTATIONS_VERSION`）
- `LEGADO_INIT_SKIP_CHECKS`（置 `false` 则不跳过检查任务）

仍必须留在 sed 里的部分：Kotlin 源码行为改动、`AndroidManifest.xml`、
`strings.xml` 已有条目、`buildSrc` 内部代码。


## 脚本分工（哪些已经交给 init.d）

| 脚本 | 现状 |
|---|---|
| `ci-sh/append-Legado-lib.sh` | 已删除；include / implementation / minifyEnabled / proguard 全部由 `10-include-legado` 完成 |
| `self-sh/000-test.sh` | 已删除；`formatKotlin` 由 `40-format-kotlin-off` 直接禁任务，不再靠删源码 |
| `ci-sh/write-signing-conf.sh` | 移到 `data/legacy/`；签名由 `20-signing` 用 AGP API 完成 |
| `ci-sh/replace-Legado-lib-version.sh` | 移到 `data/legacy/`；它被 `grep kotlinx.bundles.coroutines` 守门，从未执行，真正生效的是 `self-sh/002` |
| `ci-sh/set-gradle-configuration-cache.sh` | 已删除；它靠 `find buildSrc/src -name Commands.kt` 定位改造点，上游 buildSrc 里没有这个文件，循环体从未执行（configuration-cache 也从未真正开启） |
| `ci-sh/remove-gms.sh` / `remove-firebase.sh` | 保留（必须改上游源码与清单）；"依赖不许进图"已由 `00-exclude-google` 兜底（实测已排除 gms / firebase / com.google.gms 三个组） |

`data/legacy/` 下的脚本只作历史参考，工作流不再调用。


## 构建日志与耗时

`Build app` 默认用 `--console=plain --stacktrace --profile` 跑；`--info` 需手动开：
在 Actions 页面 `Run workflow` 时勾选 `debug_logs`。

- `--info`（可选，勾 `debug_logs` 才加）：完整任务生命周期日志（依赖解析、缓存命中、每个任务开始/结束）。它会日志体积翻 2.4 倍、同一份代码多花 1~4 分钟，所以默认关闭
- `70-task-timing.init.gradle`：把耗时 ≥50ms 的任务直接打成 `[task-time] :app:xxx 1234ms`，失败任务无论多快都打，末尾再打一行 `[task-time] build OK/FAILED`
- `--profile`：生成 `build/reports/profile` HTML 报告（含任务耗时排序），由 `Upload gradle profile` 步骤上传成 artifact，保留 3 天
