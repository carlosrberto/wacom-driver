import SwiftUI

struct AboutView: View {
    static let repository = URL(string: "https://github.com/carlosrberto/wacom-driver")!

    private var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return "Version \(version) (\(build))"
    }

    private var copyright: String? {
        Bundle.main.infoDictionary?["NSHumanReadableCopyright"] as? String
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: TabletIcon.logo(size: 80))
                .frame(width: 80, height: 80)
                .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text(AppDelegate.appName)
                    .font(.title2.weight(.semibold))
                Text(version)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("Makes the Wacom Intuos BT S work as a mouse replacement.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Text("by")
                        .foregroundStyle(.secondary)
                    Link("carlosrberto", destination: URL(string: "https://github.com/carlosrberto")!)
                }
                Link("View on GitHub", destination: Self.repository)
            }
            .font(.callout)

            VStack(spacing: 4) {
                Text("This is an unofficial driver. It is not affiliated with or endorsed by Wacom. "
                    + "Wacom and Intuos are trademarks of Wacom Co., Ltd.")
                if let copyright {
                    Text(copyright)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            Link("View License", destination: Self.repository.appendingPathComponent("blob/main/LICENSE"))
                .font(.caption)
        }
        .padding(24)
        .frame(width: 340)
        .fixedSize(horizontal: false, vertical: true)
    }
}
