# 贡献指南

欢迎提交 Issue 和 Pull Request！

## 💻 本地开发

### 环境要求

- [Flutter SDK](https://flutter.dev/docs/get-started/install) >= 3.47
- [Nuget CLI](https://learn.microsoft.com/en-us/nuget/install-nuget-client-tools?tabs=windows#nugetexe-cli)  required by `flutter_inappwebview` (windows target)
- Windows 需要先执行 `git config --global core.longpaths true`，否则部分依赖在 pub cache 内检出时可能因路径超过 MAX_PATH 报 `Filename too long`
- Linux 构建需要 GTK 3、libsecret、libepoxy 和 Wayland 开发包。Linux 发布包动态链接这些系统库。

### 安装运行

```bash
# 克隆仓库
git clone git@github.com:The-Brotherhood-of-SCU/Bugaoshan.git
# 或
git clone https://github.com/The-Brotherhood-of-SCU/Bugaoshan.git

cd Bugaoshan
```

> #### Pre-commit Hook
>
> 项目内置了 pre-commit hook，会在提交时自动对暂存的 `.dart` 文件执行 `dart format`。
>
> 克隆仓库后，将 hook 链接或复制到 `.git/hooks/`：
>
> ```bash
> # Linux / macOS
> ln -sf .githooks/pre-commit .git/hooks/pre-commit
>
> # Windows (Git Bash)
> cp .githooks/pre-commit .git/hooks/pre-commit
> ```

> #### 设置镜像源
>
> 安装依赖前设置国内镜像源：提交的 `pubspec.lock` 锁定 `pub.flutter-io.cn`，CI 的依赖解析与生成物一致性检查均按镜像进行。本地不设置镜像时，`pub get` 会把 lock 切到国际源并可能引起生成格式漂移，导致 pre-flight 的「生成物一致性检查」失败。
>
> 持久化设置：
>
> ```bash
> # Windows (管理员 PowerShell)
> setx PUB_HOSTED_URL "https://pub.flutter-io.cn" /M
> setx FLUTTER_STORAGE_BASE_URL "https://storage.flutter-io.cn" /M
>
> # Linux / macOS (添加到 shell 配置文件 ~/.bashrc, ~/.zshrc 等)
> export PUB_HOSTED_URL=https://pub.flutter-io.cn
> export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
> ```

```bash
# 安装依赖（已设镜像则直接执行）
flutter pub get

# 运行代码生成（DI & 国际化）
flutter pub run build_runner build --delete-conflicting-outputs

# 运行 App
flutter run
```

### iOS Profile 真机安装

需要以 Profile 模式在已连接的 iPhone 上验证时，使用仓库脚本：

```bash
tool/install_ios_profile.sh <device>
```

`<device>` 可以是 `xcrun devicectl list devices` 显示的设备标识、UDID 或设备名。若已经完成 Profile 构建，可用 `--no-build` 复用现有产物。

脚本的 Bundle ID 从构建产物的 `Info.plist` 读取并打印，不写死：App Store 分发准备把主应用 Bundle ID 改为 `.ios` 后缀后，写死的旧值会静默失效。改动 Bundle ID 时无需同步该脚本。

脚本会先结束旧 App 及 Widget Extension 进程，再覆盖安装并启动新包。请不要直接对正在运行的 App 反复执行 `devicectl device install app`：iOS 可能保留指向旧安装路径的 Runner 进程，表现为安装成功但启动后白屏。若启动在 15 秒内没有完成，脚本会停止等待并提示解锁或重启设备。


## 📁 项目结构

```
lib/
├── injection/            # 依赖注入（GetIt + Injectable）
├── l10n/                 # 国际化（ARB 文件及生成代码）
├── models/               # 数据模型
├── pages/                # 页面
├── providers/            # 状态管理
├── services/             # 业务逻辑与服务层
├── utils/                # 工具类与常量
├── widgets/              # 可复用 UI 组件
├── app.dart              # App 配置与主题
└── main.dart             # 入口
```


## 🛠️ 技术栈

| 类别     | 技术                                                                                                         |
| -------- | ------------------------------------------------------------------------------------------------------------ |
| 框架     | [Flutter](https://flutter.dev)                                                                               |
| 状态管理 | Provider / ChangeNotifier                                                                                    |
| 依赖注入 | [GetIt](https://pub.dev/packages/get_it) + [Injectable](https://pub.dev/packages/injectable)                 |
| 网络请求 | [Dio](https://pub.dev/packages/dio) + Cookie Manager                                                         |
| 本地存储 | [SQLite](https://pub.dev/packages/sqflite)、[SharedPreferences](https://pub.dev/packages/shared_preferences) |
| 国际化   | Flutter `flutter_localizations`                                                                              |
| 国密算法 | [dart_sm](https://pub.dev/packages/dart_sm)（SM2/SM3/SM4）                                                   |
| OCR      | [scu_ocr_lite](https://github.com/The-Brotherhood-of-SCU/scu_ocr_lite_dart)（纯 Dart 实现）                  |



## 🔄 贡献流程

1. Fork 本仓库（组织成员可直接在仓库建分支）
2. 从 **`preview`** 分支切出功能分支 (`git checkout -b feat/your-feature preview`)
3. 提交更改 (`git commit -m 'feat: add some feature'`，pre-commit 会自动执行 `dart format`)
4. 日常开发通过提交和 PR 说明改动；发版前按 [changelog skill](.agents/skills/bugaoshan-changelog/SKILL.md) 集中整理目标版本的更新说明
5. 推送分支 (`git push origin feat/your-feature`)
6. 向 **`preview` 分支**发起 Pull Request——门禁全绿且 review 通过后合并，合并会自动发布一轮预览版（无需手动操作）

> [!NOTE]
> 请勿手动推送 `v*.*.*` tag，这会导致CICD无法创建目标Tag。行为边界见 `docs/architecture/release-pipeline.md`。



## 🤖 AI Assistant Policy

本项目鼓励使用 AI 工具提升开发效率。我们关心的是代码质量与最终效果，而非内容是否由 AI 生成。

> [!IMPORTANT]  
> AI 是工具，人是责任主体。请勿直接提交（Pull Request）未经审查的 AI 生成内容。


| 原则 | 说明 |
|------|------|
| 无需披露 | 使用 AI 时不必声明、不必标注生成来源 |
| 必须复核 | AI 输出须经人工审查，确认正确、安全、可维护 |

### ✅ 推荐使用 AI 的场景
- 代码审查（Code Review）与重构建议
- 编写单元测试、补充注释与文档
- 撰写 Commit Message、Pull Request 描述
- 阅读代码、理解业务逻辑

### ⚠️ 需要人工重点审查的场景

- 编写核心业务逻辑
- 架构设计、技术选型与依赖引入
- 数据迁移、Schema 变更等不可逆操作

> [!NOTE]  
> 长程任务中建议全程人工监督，及时纠偏，避免 AI 产生“能跑即止”的妥协实现。




## 🌿 Git 分支模型与流水线 (Branching & Release Pipeline)

本项目采用严格单向流转的 **分级自动化发布流水线**：

```text
日常开发分支 (feat/*, fix/*, docs/* ...)
       │
       ▼ (发起 PR, 触发 Pre-flight 门禁)
`preview` 分支 ────► 自动触发 release.yml ────► 自动发布 vX.Y.Z-preview 预览版 (Prerelease)
       │
       ▼ (仅允许来自 preview 的 PR, 触发 Pre-flight 门禁)
`main` 分支 ───────► 自动触发 release.yml ────► 自动发布 vX.Y.Z 正式版 (Latest Release & F-Droid)
```

### 严格流转规则 (Branch Flow Policy)
- **禁止向 `main` 分支直接推送或提交日常 PR**：`main` 只能接收来自 `preview` 分支的 Pull Request。
- **所有日常功能与修复**（`feat/*`、`fix/*`、`docs/*` 等）：请统一向 **`preview`** 分支发起 Pull Request。

### 自动化发布与门禁触发
- **PR 门禁 (`pre-flight.yml`)**：向 `preview`、`main` 发起 PR 时，会自动执行分支合规检查、代码静态分析 (`dart analyze`)、生成文件漂移检测、测试套件 (`flutter test`) 以及发布前预检。
- **`preview` 分支更新**：当 feature 分支合入 `preview` 后，触发全平台构建并发布 **Preview 预发布版本**；短时间连续合并只保留最新一轮。
- **`main` 分支更新**：当 `preview` 合入 `main` 后，触发全平台构建、更新 F-Droid 元数据并发布 **Formal 正式版本**。
- **手动入口边界**：`workflow_dispatch` 仅在 `main` / `preview` 上发布（其他分支仅构建产物）；`release.yml` 不监听 tag push，手动推送任何 tag 都不会触发发布。行为细节见 `docs/architecture/release-pipeline.md`。

### 分支规范

| 分支 | 职责 | 触发动作 |
|---|---|---|
| `main` | **正式版生产分支**。仅接收来自 `preview` 的 PR（禁止日常直接提交）。 | 合并后自动创建 Tag `vX.Y.Z`，构建并发布 **Formal 正式版** (GitHub Release latest)。 |
| `preview` | **预览版预发布分支，兼日常集成分支**。所有日常功能、修复 PR 均以 `preview` 为目标分支。 | 合并后自动创建 Tag `vX.Y.Z-preview[.N]`（准备期为 `vX.Y.Z-rc[.N]`），构建并发布 **Preview 预览版** (prerelease)。 |
| `feat/*`, `fix/*` | **特性/修复工作分支**。从 `preview` 分支切出。 | 提交 PR 至 `preview` 时自动触发 Pre-flight 质量门禁检查。 |

### 质量门禁 (Pre-flight Checks)

每次向 `preview` 或 `main` 提交 Pull Request 时，GitHub Actions 会自动运行发布前检查：
1. `dart analyze --fatal-infos`：严格的 Dart 静态代码检查。
2. `flutter test`：全套单元与 Widget 测试。
3. `git status --porcelain`：代码生成物 (`build_runner` / `flutter gen-l10n`) 完整性检查。
4. Python 自动化发布脚本单元测试与版本格式预检（发布时机类检查在 CI 中为 WARN 级提示）。

---

## HarmonyOS 独立构建

根目录继续使用标准 Flutter 及根 `pubspec.yaml` / `pubspec.lock`。
HarmonyOS 使用独立清单、锁和 CPF 工作目录；DevEco 打开 `ohos/`，命令行使用
`node ohos/flutterw.cjs ...`。环境配置、签名和验证流程见 [鸿蒙开发指南](ohos/README.md)。
不要用 CPF 在根目录解析依赖，也不要把鸿蒙锁覆盖到根锁。

## 团队

**The-Brotherhood-of-SCU** — 一个非官方的四川大学开源组织

## 许可证与贡献授权

本项目源代码基于 [AGPL-3.0](LICENSE) 协议开源。

### 贡献者许可声明（CLA）

由于 AGPL-3.0 与部分应用商店的分发条款存在兼容性限制，同时也为了保障项目未来在开源协议调整上的灵活性，提交贡献前请了解以下约定：

- **保留著作权**：您仍保留对自己所提交代码的著作权，也可自由在其他地方使用自己的代码。
- **使用与分发授权**：向本仓库提交 Pull Request 或其他贡献，即表示您确认该内容为本人原创或已获得合法提交授权；在默认遵循 **Inbound = Outbound** 原则（按本项目对外发布的同一开源许可证接收与分发贡献）的基础上，您同意免费、长期（不可撤销地）授权 **The-Brotherhood-of-SCU** 及项目维护者额外按以下方式使用与分发您的贡献：
  1. 在未来需要变更协议时，按其他经 [OSI 认证](https://opensource.org/licenses) 或 [FSF 认可](https://www.gnu.org/licenses/license-list.html) 的自由开源软件（FOSS）许可证（如 MIT、Apache-2.0 等）重新许可与分发；
  2. 以兼容 Apple App Store、TestFlight 等应用商店条款的方式进行重新许可与分发。
