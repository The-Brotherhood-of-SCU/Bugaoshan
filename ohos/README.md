# HarmonyOS

本目录是 Bugaoshan 的鸿蒙平台工程，与主工程共享 `lib/` 和资源。
通用开发流程见 [CONTRIBUTING.md](../CONTRIBUTING.md)。

## 环境与构建

- 安装支持 OHOS 的 CPF Flutter 和 DevEco Studio；当前最低 API 20、目标 API 26。
- SDK 路径按 `CPF_FLUTTER_ROOT` → `ohos/local.properties` 的 `flutter.sdk`
  → `FLUTTER_ROOT` 查找。包装脚本会校验是否为 CPF SDK。
- Windows 需开启开发者模式以创建符号链接；插件路径过长时启用 Git `core.longpaths`。

在仓库根目录执行：

```sh
node ohos/flutterw.cjs precache --ohos
node ohos/flutterw.cjs pub get --no-example
node ohos/flutterw.cjs gen-l10n
node ohos/flutterw.cjs build hap --release --no-codesign
```

HAP 输出到 `ohos/.flutter-workspace/build/ohos/hap/`。
DevEco 直接打开 `ohos/`，Sync 会使用同一包装入口准备 Flutter 依赖。
Hvigor 通过 `HVIGOR_HOME`、DevEco Node 的相邻目录或 PATH 查找；
Java 使用 `JAVA_HOME` 或 DevEco 自带的 `jbr`。

## 与主工程的关系

- `.flutter-workspace/` 是忽略入库的生成目录，通过链接共享源码，
  并由 `flutter/main.dart` 注入 `OhosPlatformAdapter` 后调用主入口。
- 本目录的 Pub 清单和锁仅用于 CPF；公共依赖或资源变化时需同步审核两份清单。
  显式解析依赖只更新鸿蒙锁，构建自动解析使用 `--enforce-lockfile`。
- 应用版本只维护根 `pubspec.yaml`，包装脚本自动注入构建工作目录和原生配置。
- 不直接在根目录执行 CPF 命令，也不在 `ohos/` 直接执行 `flutter pub get`。
  代码生成和本地化命令会更新共享源码；依赖解析不会改写根清单和锁。

## 本机签名

`build-profile.json5` 保留无签名基线。将 DevEco 生成的签名配置放入
被 Git 忽略的 `ohos/.sign/sign-config.json5`，使用严格 JSON：

```json
{
  "signingConfigs": [],
  "products": { "default": "本机签名配置名称" }
}
```

`local-signing.ts` 在构建时合并配置；DevEco 写入工程的同名配置和产品选择优先。
提交前将本机签名移回 `.sign/` 并恢复无签名基线，不提交私钥、证书、密码或路径。
代理提醒、实况窗等开放能力需在最终签名 Profile 中具有对应权益。

## 检查

```sh
node --test ohos/test/*.test.cjs
node ohos/flutterw.cjs analyze
node ohos/flutterw.cjs test
```

`ohos/test/platform_services_test.dart` 需另外以绝对路径传给包装入口的 `test` 命令。
文件选择、相册保存、分享、卡片、提醒和实况窗需真机验证。
提醒额度由 Dart 根据设备运行时 API 选择：API 26 及以上 64 条，否则 30 条；
读取失败保留已有排期并在后续重试。动态图标要求 API 26+。

## QuickJS

鸿蒙版使用 [组织维护的 flutter_qjs_next](https://github.com/The-Brotherhood-of-SCU/flutter_qjs_next/tree/feat/ohos)，[鸿蒙清单](pubspec.yaml) 按完整提交哈希锁定。标准 Flutter 平台继续使用根清单中的 Pub 版本。

CPF 将插件识别为 FFI 插件。插件的 [OHOS HAR 模块](https://github.com/The-Brotherhood-of-SCU/flutter_qjs_next/tree/949bea7c1d23b7417e0e3506421c59b8a2332ae7/ohos) 根据 Flutter 目标编译 ARM64 或 x86_64 的 `libflutter_qjs_next.so`，Dart 绑定直接打开随包动态库。应用直接调用 `createJsRuntime()`。升级时先在插件分支验证新版本，再更新鸿蒙清单的 `ref`，通过 `node ohos/flutterw.cjs pub get --no-example` 刷新鸿蒙锁。

可在独立的 x86_64 模拟器上运行[表单冒烟测试](test/quickjs_smoke.dart)。测试 HAP 与正式应用共用包名，入口仅使用本地模拟数据，连续两次创建表单、触发动态必填、校验字符串长度并释放引擎。成功时屏幕显示 `QuickJS PASS`。在仓库根目录执行以下命令生成测试包，再按常规流程安装并启动。完成后重新构建默认入口的 HAP。

```sh
node ohos/flutterw.cjs build hap --release --target-platform=ohos-x64 --no-codesign --target="$PWD/ohos/test/quickjs_smoke.dart"
```
