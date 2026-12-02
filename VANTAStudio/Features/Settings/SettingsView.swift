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
                NavigationLink("Device Information") {
                    DeviceInformationView()
                }
                NavigationLink("About the App") {
                    AboutAppView()
                }
                NavigationLink("Licenses") {
                    AboutPlaceholderView(title: "Licenses", message: "Third-party notices will be listed here when dependencies are selected.")
                }
                NavigationLink("Library") {
                    MediaLibraryView()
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

struct AboutAppView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Precision video processing. Built for creators.")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(VANTATheme.textPrimary)

                Text("VANTA STUDIO is a native video workspace focused on reliable local media handling, advanced encoding and optional AI-assisted enhancement.")
                    .font(.system(size: 14))
                    .foregroundStyle(VANTATheme.textSecondary)

                Text("Core processing is designed to keep original media safe and run locally. Optional cloud services will be clearly identified before selected media is uploaded.")
                    .font(.system(size: 14))
                    .foregroundStyle(VANTATheme.textSecondary)

                Text("Some features shown in this beta are planned and are not yet available.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(VANTATheme.amber)
            }
            .padding(24)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("About the App")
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
