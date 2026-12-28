# 办事大厅动态表单

学校可以给同一事项下发多张表单。每张表单有自己的字段权限、预填值和数据源，同名字段按表单编号隔离。事项共用本次发起人的部门编号。

## 从目录到编辑器

目录查询跟随全局学生类型。每一页都带上学校的服务角色参数 `identity`，本科生对应 `42`，研究生合并硕士（`431`）和博士（`432`）的结果，按事项编号去重。切换学生类型会重新加载目录。角色筛选只决定列表范围，不能用来判断账号是否有申请权限。

| 入口 | 职责 |
|---|---|
| [ServiceFormLoader](../../lib/scu_backend/service_hall/service_form_loader.dart) | 并行获取流程和发起数据，按生效的表单编号获取各自的插件，核对编号与权限。 |
| [ServiceFormSchema](../../lib/scu_backend/service_hall/form/models/service_form_schema.dart) | 合并插件、权限和预填，建立字段索引和数据源依赖图。 |
| [ServiceFormSupport](../../lib/scu_backend/service_hall/form/rules/service_field_constraints.dart) | 检查控件、规则和取数依赖。任一表单无法完整处理时，整个事项保留只读预览与学校网页入口。 |
| [ServiceFormController](../../lib/scu_backend/service_hall/form/engine/service_form_controller.dart) | 持有单张表单的值和动态选项，计算显隐及必填，校验并组装字段。 |
| [ServiceFormScheduler](../../lib/scu_backend/service_hall/form/engine/service_form_scheduler.dart) | 按依赖顺序取数，处理过期响应和失败重试。数据加载函数由外部传入。 |
| [ServiceFormSession](../../lib/pages/campus/service_hall/service_form_session.dart) | 绑定 API 和各表调度器，管理本次办理的加载、校验、附件上传、提交与重置。 |
| [编辑器](../../lib/pages/campus/service_hall/service_form_editor.dart) | 监听会话，按顺序合并相邻的同类字段，并将校验问题转换为本地化提示。 |

预览页只读取已解析的内容，跳过编辑会话和辅助取数。离开编辑器或登出后会话销毁，在途结果随之失效。只有用户点击提交后才会校验所有表单、上传可见字段的本地附件，最后将各表数据按编号合并发给学校。

## 规则执行

[表单模型](../../lib/scu_backend/service_hall/form/models/) 保存权限、字段和预填信息。[规则](../../lib/scu_backend/service_hall/form/rules/) 负责组件约束、显隐动作和校验。[执行逻辑](../../lib/scu_backend/service_hall/form/engine/) 负责状态、取数和序列化。需要求值的 `ShowHide` 条件、`Validate.type=2` 和旧版日期顺序规则共用 [QuickJS](../../lib/scu_backend/service_hall/expression/service_js_engine.dart)。普通必填、字数、日期范围和预定义格式校验仍由 Dart 处理。

1. [转换器](../../lib/scu_backend/service_hall/expression/service_expression_parser.dart) 跳过字符串字面量和注释，只转换字段占位符、`new Date(` 和已知服务端函数 `{f_dateDayMinus}(`。遇到未知 `{f_...}` 服务端函数、空规则或超长规则（超过 4096 个 UTF-16 码元），整个事项仅预览；其余 JS 语法与运行时错误交由 QuickJS 沙箱处理。
2. 例如 `{p_SelectV2_186}[0].value==5` 会转换为 `first(v[0]) == 5`。规则中引用的字段按首次出现顺序去重，运行时单独传参。国家传名称，数字控件传解析后的数值，多选传字符串列表。表单内容不拼接进 JS 源码。
3. 每张表在首次编译规则时创建独立的 QuickJS 运行时。控制器预编译发起节点的规则并复用函数，单表至多 256 个函数，退出或登出时释放。JS 同步执行，单次调用限时 10 毫秒，单个运行时的 JS 堆限制为 8 MiB。禁用 Web API，不注册网络、文件、认证和原生调用通道。
4. 平台缺少引擎、编译或执行失败时，停止编辑并提供学校网页入口。提交阶段会再次检查规则状态，避免在校验失败时上传附件。没有表达式的表单无需加载原生库。Android、iOS、Linux、macOS、Windows 使用插件的原生实现。[鸿蒙](../../ohos/README.md#quickjs) 使用组织维护的插件分支，由插件完成 HAR 构建和动态库加载。Web 上需要求值的表单走只读预览。

## 一次字段变化

以“学院 → 自动带出专业 → 加载班级选项”为例。

1. 控件调用会话的 `change`。预填、用户输入和取数回包都由控制器的 `setValues` 统一转换。外部只能读取 `values`。
2. 控制器按服务端顺序应用命中的显隐动作，后续动作可以覆盖前面的设置。若规则要求清空隐藏字段，会继续计算到没有值需要清空。渲染和校验读取同一份结果。
3. 学院变化时，调度器立即清空旧专业和班级选项，使这条链上的旧请求失效。专业回填完成后再编码班级请求参数。缺少输入时跳过请求，多个独立上游可以并行。
4. 过期响应无法写入或结束新请求的加载状态。失败重试只重新执行失败的数据源及受阻的下游。取数失败后，用户手动补全的可见、可编辑字段仍按自身类型提交。循环依赖在进入编辑器前识别。

## 扩展入口

- 新字段先补 [类型识别](../../lib/scu_backend/service_hall/form/models/service_field_type.dart) 和 [元数据约束](../../lib/scu_backend/service_hall/form/rules/service_field_constraints.dart)，再补 [双向转换](../../lib/scu_backend/service_hall/form/engine/service_form_codec.dart)、[校验](../../lib/scu_backend/service_hall/form/rules/service_form_validation.dart) 和 [控件选择](../../lib/pages/campus/service_hall/service_form_content.dart)。使用不同事项的模拟数据验证相同插件的行为。
- 扩展表达式时，在 [转换器](../../lib/scu_backend/service_hall/expression/service_expression_parser.dart) 声明允许的语法。学校自定义函数只在核对语义后加入 [本地函数](../../lib/scu_backend/service_hall/expression/service_js_functions.dart)，同时补充正常、空值和拒绝用例。

## 测试

日常运行 `flutter test` 或 `flutter test --no-pub test/service*test.dart` 即可。测试进程不会启动 CMake 或 C++ 编译器。没有 QuickJS 测试库时，只有实际执行 JS 的集成用例会跳过。字段解析、表达式语法检查、参数转换、静态校验、取数调度和多表单模拟提交仍会执行。抓包校准另需本地私有样本。

要在本地运行原生集成测试，可以任选一种方式。

- 已有与当前插件版本、宿主系统及架构匹配的测试库时，设置环境变量 `FLUTTER_QJS_NEXT_TEST_LIB` 指向该库的绝对路径，然后运行测试。路径或 ABI 有误会导致测试失败。
- 已安装 CMake 和 C/C++ 编译器时，在项目根目录执行 `dart tool/build_quickjs_test.dart`。[构建工具](../../tool/build_quickjs_test.dart) 从当前解析的插件源码生成宿主机动态库。后续运行 `flutter test` 会自动使用 `build/test-lib/` 中的库。升级插件或清理构建目录后可重新执行该命令。
