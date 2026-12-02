import SwiftUI
import UIKit

struct SettingsView: View {
    var body: some View {
        List {
            Section {
                NavigationLink {
                    AboutView()
                } label: {
                    Label("About VANTA STUDIO", systemImage: "info.circle")
                }

                NavigationLink {
                    DeviceInformationView()
                } label: {
                    Label("Device Information", systemImage: "iphone")
                }
            } header: {
                Text("App")
            }

            Section {
                LabeledContent("Version", value: AppVersion.display)
                LabeledContent("Platform", value: "iOS")
                LabeledContent("Local library", value: "On device")
            } header: {
                Text("Information")
            }

            Section {
                Text("Account, subscription, cloud rendering and admin tools will appear when their secure services are connected.")
                    .font(.system(size: 12))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AboutView: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("VANTA STUDIO")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .tracking(1.5)
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Precision video processing. Built for creators.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                    Text(AppVersion.display)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(VANTATheme.cyan)
                }
                .padding(.vertical, 8)
            }

            Section("Resources") {
                NavigationLink("Patch Notes") {
                    AboutPlaceholderView(title: "Patch Notes", message: "Release notes will be published with each app version.")
                }
                NavigationLink("Licenses") {
                    AboutPlaceholderView(title: "Licenses", message: "Third-party notices will be listed here when dependencies are selected.")
                }
                NavigationLink("Library") {
                    AboutPlaceholderView(title: "Library", message: "Your imported videos are stored locally in the VANTA application library.")
                }
            }

            Section {
                Text("VANTA STUDIO is in early beta. Processing features will be enabled only after their underlying engines pass validation.")
                    .font(.system(size: 12))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DeviceInformationView: View {
    var body: some View {
        List {
            LabeledContent("Device", value: UIDevice.current.model)
            LabeledContent("Operating System", value: UIDevice.current.systemVersion)
            LabeledContent("App Version", value: AppVersion.display)
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Device Information")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AboutPlaceholderView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(VANTATheme.textTertiary)
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(VANTATheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private enum AppVersion {
    static var display: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let build = info["CFBundleVersion"] as? String ?? "1"
        return "Beta \(version) (\(build))"
    }
}
