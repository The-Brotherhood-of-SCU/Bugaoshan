# 办事大厅动态表单

学校可以给同一事项下发多张表单。每张表单有自己的字段权限、预填值和数据源，同名字段按表单编号隔离。事项共用本次发起人的部门编号。

## 从目录到编辑器

目录查询跟随全局学生类型。每一页都带上学校的服务角色参数 `identity`，本科生对应 `42`，研究生合并硕士（`431`）和博士（`432`）的结果，按事项编号去重。切换学生类型会重新加载目录。角色筛选只决定列表范围，不能用来判断账号是否有申请权限。

| 入口 | 职责 |
|---|---|
| [ServiceFormLoader](../../lib/scu_backend/service_hall/service_form_loader.dart) | 并行获取流程和发起数据，按生效的表单编号获取各自的插件，核对编号与权限。 |
| [ServiceFormSchema](../../lib/scu_backend/service_hall/service_form_schema.dart) | 合并插件、权限和预填，建立字段索引和数据源依赖图。 |
| [ServiceFormSupport](../../lib/scu_backend/service_hall/service_field_constraints.dart) | 检查控件、规则和取数依赖。任一表单无法完整处理时，整个事项保留只读预览与学校网页入口。 |
| [ServiceFormController](../../lib/scu_backend/service_hall/service_form_controller.dart) | 持有单张表单的值和动态选项，计算显隐及必填，校验并组装字段。 |
| [ServiceFormScheduler](../../lib/scu_backend/service_hall/service_form_scheduler.dart) | 按依赖顺序取数，处理过期响应和失败重试。数据加载函数由外部传入。 |
| [ServiceFormSession](../../lib/pages/campus/service_hall/service_form_session.dart) | 绑定 API 和各表调度器，管理本次办理的加载、校验、附件上传、提交与重置。 |
| [编辑器](../../lib/pages/campus/service_hall/service_form_editor.dart) | 监听会话，按顺序合并相邻的同类字段，并将校验问题转换为本地化提示。 |

预览页只读取已解析的内容，跳过编辑会话和辅助取数。离开编辑器或登出后会话销毁，在途结果随之失效。只有用户点击提交后才会校验所有表单、上传可见字段的本地附件，最后将各表数据按编号合并发给学校。

## 一次字段变化

以“学院 → 自动带出专业 → 加载班级选项”为例。

1. 控件调用会话的 `change`。预填、用户输入和取数回包都由控制器的 `setValues` 统一转换。外部只能读取 `values`。
2. 控制器按服务端顺序应用命中的显隐动作，后续动作可以覆盖前面的设置。若规则要求清空隐藏字段，会继续计算到没有值需要清空。渲染和校验读取同一份结果。
3. 学院变化时，调度器立即清空旧专业和班级选项，使这条链上的旧请求失效。专业回填完成后再编码班级请求参数。缺少输入时跳过请求，多个独立上游可以并行。
4. 过期响应无法写入或结束新请求的加载状态。失败重试只重新执行失败的数据源及受阻的下游。循环依赖在进入编辑器前识别。

## 扩展入口

- 新字段先补 [类型识别](../../lib/scu_backend/service_hall/service_field_type.dart) 和 [元数据约束](../../lib/scu_backend/service_hall/service_field_constraints.dart)，再补 [双向转换](../../lib/scu_backend/service_hall/service_form_codec.dart)、[校验](../../lib/scu_backend/service_hall/service_form_validation.dart) 和 [控件选择](../../lib/pages/campus/service_hall/service_form_content.dart)。使用不同事项的模拟数据验证相同插件的行为。
- 新表达式在 [规则解析器](../../lib/scu_backend/service_hall/service_showhide_rule.dart) 中扩展。所有分支在加载时检查，运行时仅对已支持的表达式求值。未知语法保留预览。
- 运行 `flutter test --no-pub test/service*test.dart` 验证解析、联动、控件和模拟提交。私人抓包样本缺失时，校准测试会跳过。
