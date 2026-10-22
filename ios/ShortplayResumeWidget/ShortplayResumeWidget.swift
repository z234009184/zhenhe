import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

@main
struct ShortplayResumeWidgetBundle: WidgetBundle {
  var body: some Widget { ShortplayResumeWidget() }
}

struct ShortplayResumeWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: ShortplayResumeAttributes.self) { context in
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 6) {
          ResumeAppIcon()
          Text("蛋蛋不语").font(.caption.weight(.semibold))
          Spacer(minLength: 0)
        }
        HStack(spacing: 12) {
          ResumePoster(fileName: context.state.coverFileName)
            .frame(width: 50, height: 68).clipShape(RoundedRectangle(cornerRadius: 7))
          VStack(alignment: .leading, spacing: 6) {
            Text(context.state.title).font(.headline).lineLimit(2)
            Text(context.state.displaySubtitle)
              .font(.subheadline).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
          }
          Spacer(minLength: 0)
          if let url = resumeURL(context.attributes.token) {
            Link(destination: url) {
              Text(context.isStale ? "打开 App" : "继续播放")
                .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 11)
                .background(Color.orange, in: RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityLabel("继续播放\(context.state.title)，\(context.state.displaySubtitle)")
          }
        }
      }
      .padding(16).foregroundStyle(.white)
      .activityBackgroundTint(.black)
      .activitySystemActionForegroundColor(.white)
      .widgetURL(resumeURL(context.attributes.token))
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          HStack(spacing: 8) {
            ResumeAppIcon()
            ResumePoster(fileName: context.state.coverFileName)
              .frame(width: 40, height: 54).clipShape(RoundedRectangle(cornerRadius: 6))
          }
        }
        DynamicIslandExpandedRegion(.trailing) {
          if let url = resumeURL(context.attributes.token) {
            Link(destination: url) {
              Label("继续播放", systemImage: "play.fill").font(.caption.weight(.semibold)).foregroundStyle(.orange)
            }
          }
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 3) {
            Text(context.state.title).font(.headline).lineLimit(1)
            Text("蛋蛋不语 · \(context.state.displaySubtitle)")
              .font(.caption).foregroundStyle(.secondary).lineLimit(1)
          }.frame(maxWidth: .infinity, alignment: .leading)
        }
      } compactLeading: {
        ResumeAppIcon()
      } compactTrailing: {
        // 收起时只保留续播图标，避免剧集和进度文字把灵动岛横向撑长。
        Image(systemName: "play.fill")
          .font(.system(size: 12, weight: .semibold)).foregroundStyle(.orange)
          .frame(width: 16, height: 20)
          .accessibilityLabel("继续播放\(context.state.title)，\(context.state.displaySubtitle)")
      } minimal: {
        ResumeAppIcon().accessibilityLabel("\(context.state.title)，\(context.state.displaySubtitle)")
      }
      .widgetURL(resumeURL(context.attributes.token))
      .keylineTint(.orange)
    }
  }
}

private struct ResumeAppIcon: View {
  var body: some View {
    // 实时活动按图片原始点数限制渲染，资源使用 20pt 的 1x/2x/3x，不能放入 1024pt 原图。
    Image("ZhenheBrand", bundle: .main)
      .renderingMode(.original)
      .resizable().scaledToFit().frame(width: 20, height: 20)
      .clipShape(RoundedRectangle(cornerRadius: 5))
      .accessibilityLabel("蛋蛋不语")
  }
}

private func resumeURL(_ token: String) -> URL? {
  ShortplayResumeConfiguration.current?.resumeURL(token: token)
}

private struct ResumePoster: View {
  let fileName: String?
  private var image: UIImage? {
    // 仅允许当前功能生成的单个文件名，禁止路径穿越或读取其他共享文件。
    guard let fileName, fileName.hasPrefix("poster-"), fileName.hasSuffix(".jpg"),
      !fileName.contains("/"), !fileName.contains(".."),
      let appGroup = ShortplayResumeAttributes.appGroup,
      let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    else { return nil }
    return UIImage(contentsOfFile: group.appendingPathComponent("ShortplayResume").appendingPathComponent(fileName).path)
  }
  var body: some View {
    if let image {
      Image(uiImage: image).resizable().scaledToFill().clipped().accessibilityHidden(true)
    } else {
      ZStack {
        Color.white.opacity(0.12)
        Image(systemName: "play.rectangle.fill").font(.title3).foregroundStyle(.orange)
      }.accessibilityHidden(true)
    }
  }
}
