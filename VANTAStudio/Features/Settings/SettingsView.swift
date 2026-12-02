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
                    PatchNotesView()
                }
                NavigationLink("Device Information") {
                    DeviceInformationView()
                }
                NavigationLink("About the App") {
                    AboutAppView()
                }
                NavigationLink("Licenses") {
                    LicensesView()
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
            LabeledContent("Device Type", value: UIDevice.current.model)
            LabeledContent("Operating System", value: UIDevice.current.systemVersion)
            LabeledContent("App Version", value: AppVersion.display)
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Device Information")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PatchNotesView: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("VANTA STUDIO")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Beta 0.1.0 · Initial Release")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(VANTATheme.cyan)
                }
                .padding(.vertical, 6)
            }

            Section("What's Included") {
                Label("Native iPhone and iPad workspace", systemImage: "rectangle.split.2x1")
                Label("Import videos from Photos and Files", systemImage: "square.and.arrow.down")
                Label("Private, on-device media library", systemImage: "internaldrive")
                Label("Video metadata and audio-track inspection", systemImage: "info.circle")
                Label("Video preview and cached thumbnails", systemImage: "play.rectangle")
            }

            Section("Not Available in This Beta") {
                Text("Compression, export, AI enhancement, cloud rendering, accounts and subscriptions are not connected yet. These features will appear in patch notes after their underlying services are implemented and validated.")
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Patch Notes")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct LicensesView: View {
    private let appleFrameworks = [
        "AVFoundation",
        "AVKit",
        "CoreMedia",
        "CoreTransferable",
        "CryptoKit",
        "ImageIO",
        "PhotosUI",
        "SwiftUI",
        "UIKit"
    ]

    var body: some View {
        List {
            Section("Apple Platform Frameworks") {
                ForEach(appleFrameworks, id: \.self) { framework in
                    Text(framework)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VANTATheme.textPrimary)
                }

                Text("These frameworks are supplied by Apple and are governed by Apple's applicable developer and platform terms.")
                    .font(.system(size: 12))
                    .foregroundStyle(VANTATheme.textSecondary)
            }

            Section("Third-Party Components") {
                Text("No third-party Swift packages are currently declared in the app project. Applicable notices will be added here before any third-party dependency is distributed.")
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
            }

            Section("Encoding Engine") {
                Text("HandBrake/libhb is a planned candidate and is not bundled in this beta. Its GPL-2.0 licensing and dependency obligations must be reviewed and approved before integration or distribution.")
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
            }

            Section("Project License") {
                Text("A project-wide source-code license has not been selected. No open-source license is implied by this screen.")
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Licenses")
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
