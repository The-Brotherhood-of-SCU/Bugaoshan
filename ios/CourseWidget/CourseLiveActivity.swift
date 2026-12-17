import ActivityKit
import Foundation
import SwiftUI
import WidgetKit

// 数据契约见 CourseLiveActivityAttributes.swift：那份文件同时编入
// Runner 与扩展，本文件只含 SwiftUI 视图，仅编入扩展。

// MARK: - 辅助方法

@available(iOS 16.1, *)
private func safeTimerInterval(from start: Date, to end: Date) -> ClosedRange<Date> {
  let lower = min(start, end)
  let upper = max(start, end)
  if lower == upper {
    return lower...upper.addingTimeInterval(1)
  }
  return lower...upper
}

@available(iOS 16.1, *)
private func formatEndTime(_ date: Date) -> String {
  let formatter = DateFormatter()
  formatter.dateFormat = "HH:mm"
  return formatter.string(from: date)
}

@available(iOS 16.1, *)
private func formatNextCourseLine(_ name: String, location: String?) -> String {
  let line = widgetLocalizedFormat("liveActivity.nextCourse", name)
  guard let location, !location.isEmpty else { return line }
  return "\(line) · \(location)"
}

// MARK: - Live Activity Widget 配置

/// 课程实时活动的 Widget 配置组件。
///
/// 定义锁屏横幅与灵动岛（展开、紧凑与最小化）展示形态。
/// 倒计时采用 SwiftUI 的 `Text(timerInterval:countsDown:)`，
/// 由系统运行时自动驱动倒计时刷新，避免通过前后台通信触发高频更新。
@available(iOS 16.1, *)
public struct CourseLiveActivity: Widget {
  public let kind: String = "CourseLiveActivity"

  public init() {}

  public var body: some WidgetConfiguration {
    ActivityConfiguration(for: CourseLiveActivityAttributes.self) { context in
      // MARK: 锁屏横幅界面
      CourseLockScreenView(context: context)
    } dynamicIsland: { context in
      DynamicIsland {
        // MARK: 灵动岛 - 展开态（长按呈现）
        // 摄像头所在行两侧的可用宽度很窄，课程名、地点放在 leading/trailing 会被截断。
        // 因此只使用 .bottom 区域：摄像头所在行留空，内容整体位于其下方并占满灵动岛宽度，
        // 灵动岛也会随之纵向加长以容纳多行内容。
        DynamicIslandExpandedRegion(.bottom) {
          CourseLiveActivityExpandedView(state: context.state)
            // 灵动岛展开态高度有限：限制最大字号档位，避免大字号下截断或溢出高度上限。
            // 注意该限制需应用在视图外层，内部 @ScaledMetric 才能读到限制后的字号档位。
            .dynamicTypeSize(.large ... .xxLarge)
        }
      } compactLeading: {
        // MARK: 灵动岛 - 紧凑左侧（仅书本图标，课程名过长会被截断，展开态再显示）
        Image(systemName: "book.closed.fill")
          .foregroundColor(.cyan)
          .font(.caption2)
      } compactTrailing: {
        // MARK: 灵动岛 - 紧凑右侧（自更新倒计时）
        // 注意：Text(timerInterval:) 自身会撑满可用宽度，若不固定宽度会把整个紧凑态灵动岛拉长。
        Text(
          timerInterval: safeTimerInterval(from: context.state.startAt, to: context.state.endAt),
          countsDown: true
        )
        .monospacedDigit()
        .font(.caption2.weight(.semibold))
        .foregroundColor(.orange)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        // 48pt 可完整容纳常规课程倒计时（1:59:59 实测约 44pt）。
        .frame(width: 48, alignment: .trailing)
      } minimal: {
        // MARK: 灵动岛 - 最小化（多活动并存时的图标）
        Image(systemName: "book.closed.fill")
          .foregroundColor(.cyan)
          .font(.caption2)
      }
    }
  }
}

// MARK: - 灵动岛展开态视图

@available(iOS 16.1, *)
private struct CourseLiveActivityExpandedView: View {
  let state: CourseLiveActivityAttributes.ContentState

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  /// 倒计时宽度随 Dynamic Type 同步缩放：默认字号下 92pt 可容纳最长 10 小时的
  /// "10:00:00"，放大字号时同步加宽，避免用 minimumScaleFactor 把倒计时缩得过小。
  @ScaledMetric(relativeTo: .title3) private var timerWidth: CGFloat = 92

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      // 顶行：课程名与倒计时
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Image(systemName: "book.closed.fill")
          .foregroundColor(.cyan)
          .font(.title3)
        Text(state.courseName)
          .font(.headline)
          .multilineTextAlignment(.leading)
          // 展开态高度有系统上限，课程名只保留一行以给地点多留空间。
          .lineLimit(1)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 8)
        Text(
          timerInterval: safeTimerInterval(from: state.startAt, to: state.endAt),
          countsDown: true
        )
        .monospacedDigit()
        .font(.title3.weight(.bold))
        .foregroundColor(.orange)
        .lineLimit(1)
        // Text(timerInterval:) 会撑满可用宽度，用固定宽度限制它挤压课程名。
        // 注意不能对 timerInterval 文本使用 fixedSize(horizontal: true)：
        // iOS 27 上会得到 NaN 宽度，导致整个展开态布局崩溃。
        .multilineTextAlignment(.trailing)
        .frame(width: timerWidth, alignment: .trailing)
      }

      // 次行：地点与下课时刻
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        if !state.location.isEmpty {
          Image(systemName: "mappin.and.ellipse")
            .foregroundColor(.secondary)
            .font(.caption)
          Text(state.location)
            .font(.caption)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.leading)
            // 默认字号下地点可占两行；大字号时收紧为一行，避免撑破高度上限。
            .lineLimit(dynamicTypeSize > .large ? 1 : 2)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 8)
        Text(widgetLocalizedFormat("liveActivity.classEndsAt", formatEndTime(state.endAt)))
          .font(.caption)
          .foregroundColor(.secondary)
          .lineLimit(1)
          // 让下课时刻优先占满自身宽度，避免大字号时挤压地点文本。
          .layoutPriority(1)
      }

      // 底行：下一节课程预览（若有）
      if let nextCourse = state.nextCourseName, !nextCourse.isEmpty {
        Divider()
          .padding(.vertical, 2)
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          Image(systemName: "arrow.forward.circle.fill")
            .foregroundColor(.blue)
            .font(.caption)
          Text(formatNextCourseLine(nextCourse, location: state.nextLocation))
            .font(.caption)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.leading)
            // 下一节课程与当前课程一样只占一行，避免三行同时换行超出高度上限。
            .lineLimit(1)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
        }
      }
    }
    .padding(.horizontal, 4)
    .padding(.top, 4)
    // 底部留出 5pt，让末行内容远离灵动岛底部的圆角，避免左右下角轻微遮挡。
    .padding(.bottom, 5)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

// MARK: - 锁屏视图组件

@available(iOS 16.1, *)
private struct CourseLockScreenView: View {
  let context: ActivityViewContext<CourseLiveActivityAttributes>

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      // 顶行：课程名与倒计时
      HStack(alignment: .center) {
        HStack(spacing: 6) {
          Image(systemName: "book.closed.fill")
            .font(.subheadline)
            .foregroundColor(.cyan)
          Text(context.state.courseName)
            .font(.headline)
            .lineLimit(1)
        }
        Spacer()
        HStack(spacing: 4) {
          Image(systemName: "timer")
            .font(.caption2)
            .foregroundColor(.secondary)
          Text(
            timerInterval: safeTimerInterval(from: context.state.startAt, to: context.state.endAt),
            countsDown: true
          )
          .monospacedDigit()
          .font(.subheadline.weight(.semibold))
          .foregroundColor(.orange)
        }
      }

      // 次行：地点与下课时刻
      HStack {
        if !context.state.location.isEmpty {
          Label(context.state.location, systemImage: "mappin.and.ellipse")
            .font(.caption)
            .foregroundColor(.secondary)
            .lineLimit(1)
        }
        Spacer()
        Text(widgetLocalizedFormat("liveActivity.classEndsAt", formatEndTime(context.state.endAt)))
          .font(.caption2)
          .foregroundColor(.secondary)
      }

      // 底行：下一节课程预览（若有）
      if let nextCourse = context.state.nextCourseName, !nextCourse.isEmpty {
        Divider()
          .padding(.vertical, 2)
        HStack(spacing: 6) {
          Image(systemName: "arrow.forward.circle.fill")
            .font(.caption2)
            .foregroundColor(.blue)
          Text(widgetLocalizedFormat("liveActivity.nextCourse", nextCourse))
            .font(.caption)
            .foregroundColor(.secondary)
            .lineLimit(1)
          if let nextLoc = context.state.nextLocation, !nextLoc.isEmpty {
            Text("· \(nextLoc)")
              .font(.caption)
              .foregroundColor(.secondary)
              .lineLimit(1)
          }
        }
      }
    }
    .padding(14)
    .activityBackgroundTint(Color(.systemBackground).opacity(0.85))
    .activitySystemActionForegroundColor(Color.primary)
  }
}
