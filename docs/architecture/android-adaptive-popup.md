# 响应式弹层与折叠热切换

本文记录 [`popupOrNavigate`](../../lib/widgets/route/router_utils.dart) 在宽屏弹层、折叠态全屏与返回导航之间的当前实现。折叠/展开后窗口比例异常属于缺陷处理；本实现是在同一弹层路由内随窗口尺寸切换布局的缓解机制，不宣称消除系统级窗口重载的根因。

## 屏幕分类与分发

[`getScreenSizeType`](../../lib/widgets/route/router_utils.dart) 依据 `MediaQuery` 的逻辑宽高分类：

| 条件 | 分类 | `popupOrNavigate` 行为 |
|---|---|---|
| `Orientation.landscape` | `landscape` | 打开宽屏悬浮弹层 |
| 竖屏且宽、高均大于 600 | `bigPortrait` | 打开宽屏悬浮弹层 |
| 其余情况 | `smallPortrait` | 使用普通 `Navigator.push(MaterialPageRoute)` 全屏打开 |

如果当前上下文已经位于 `PopupContext.isInPopup` 中，弹层内的跳转直接在内部 Navigator 压入 `MaterialPageRoute`，不再套第二层 Dialog。

## 弹层结构

[`_adaptivePopupContent`](../../lib/widgets/route/router_utils.dart) 使用一个固定的子树承载响应式布局：

```text
showDialog(useRootNavigator: false, useSafeArea: false)
└─ PopupContext(isInPopup: true, isCurrent: ...)
   └─ SafeArea（仅非全屏时启用四边安全区）
      └─ Dialog（背景色、圆角/直角、裁剪）
         └─ SizedBox（当前窗口形态的宽高）
            └─ Fragment（内部 Navigator）→ 页面内容
```

`showDialog` 显式关闭默认的 `useSafeArea`，避免 `DialogRoute` 自带的 `SafeArea` 在折叠为小屏后继续裁掉状态栏和导航栏区域；安全区改由树内的 `SafeArea` 按当前形态开关，`Dialog` 的 `insetPadding` 在全屏时为 `EdgeInsets.zero`，其余情况使用 `Dialog` 默认值。

| 形态 | 宽度 | 高度 | 外观 |
|---|---|---|---|
| 横屏 | 窗口宽度的 1/2 | 窗口高度减 48 | 居中圆角 `Dialog` |
| 大屏竖屏 | 窗口宽度的 2/3 | 窗口高度的 2/3 | 居中圆角 `Dialog` |
| 折叠后小屏竖屏 | 弹层内 `SizedBox` 为窗口宽度 | 弹层内 `SizedBox` 为窗口高度 | 无圆角、无外边距，`Material` 使用 `scaffoldBackgroundColor`，铺满整屏 |

## 折叠热切换与状态保留

`showDialog` 的 builder 每次重建时读取当前 `MediaQuery`，只改变外层约束、圆角、背景色、`SafeArea` 开关与 `SizedBox` 尺寸：

- 路由与内部 Navigator 保持不变，二级页面不会因折叠/展开被重新压栈或丢失。
- 页面内部的本地状态（例如“动画时长”页的临时滑块值）随同一 State 保留。
- 弹层内通过 [`PopupContext`](../../lib/widgets/route/popup_context.dart) 标识嵌套上下文；在弹层中再次调用 `popupOrNavigate` 走内部 Navigator，不创建新的 Dialog。
- 弹层内页面的返回操作只退出内部当前页；根弹层通过遮罩或系统返回关闭。

键盘出现时，`Dialog` 仍负责 `viewInsets` 的避让；全屏状态只是关闭外层 SafeArea 与圆角/外边距，安全区的页面内容仍由页面自身的布局处理。

## 安全区与交互边界

- `showDialog` 使用 `useRootNavigator: false`，在当前 Navigator 上展示弹层；`useSafeArea: false` 只关闭 `DialogRoute` 的整层安全区包装，不是关闭页面的安全区处理。
- 非全屏时，`SafeArea` 的四边启用，保持原有宽屏弹层不与状态栏、导航栏重叠的约束。
- 全屏时，`SafeArea` 的四边关闭，`SizedBox` 使用窗口的完整逻辑宽高，页面覆盖整个屏幕；这样既不会出现上下遮罩留边，也不会在边缘留下可点击并触发 `barrierDismissible` 的空区。
- `showDialog` 的 `barrierDismissible` 为 `true`；全屏时因为内容铺满整屏，安全区边缘不再暴露遮罩区域。
- 根弹层关闭后返回调用页面；小屏直接进入普通全屏路由，行为与宽屏弹层不同，是设计上的分支而不是折叠后的热切换目标。

## 验证状态

- [`adaptive_popup_hot_switch_test.dart`](../../test/adaptive_popup_hot_switch_test.dart) 设置 1000×1400 视口与顶部 80 / 底部 60 的安全区 padding：
  - 大屏打开弹层时宽度约为 2/3；
  - 进入二级页后修改临时计数；
  - 折叠为 500×1400 时，二级页仍在树中且计数保留，页面从 `(0, 0)` 开始并填满 500×1400；
  - 再展开回 1000×1400 时恢复悬浮弹层宽度，二级页与计数仍保留。
- [`graduate_popup_close_test.dart`](../../test/graduate_popup_close_test.dart) 覆盖宽屏弹层中关闭、返回与遮罩交互的既有行为。
- 已在 vivo X Fold 5（OriginOS 7）手动验证：内屏打开「软件设置」弹层 → 进入「动画时长」二级页并修改临时值 → 折叠到外屏后弹层铺满整屏、二级页与临时值保留 → 展开后恢复悬浮弹层；顶部/底部边缘点击和返回逻辑正常。

## 已知限制

- Widget 测试模拟 `MediaQuery` 尺寸与 `view.padding`，不等于真机的折叠铰链事件、系统窗口重载、分屏或多窗口组合；对应变化仍以真机回归为准。
- 当前实现定位为窗口比例异常问题的 bugfix 缓解：不同厂商系统在折叠/展开时的窗口重排行为仍由系统决定，不能保证对所有折叠设备、所有分屏与多窗口模式产生相同结果。
- 仅 vivo X Fold 5 与 HONOR GT Pro 两款设备参与当前真机样本；其他同品牌或不同品牌设备的实际效果未验证。
