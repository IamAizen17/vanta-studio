import SwiftUI
import UIKit

struct BugReportView: View {
    @State private var title = ""
    @State private var steps = ""
    @State private var expected = ""
    @State private var actual = ""
    @State private var additionalDetails = ""

    private var reportText: String {
        [
            "VANTA STUDIO Bug Report",
            "Title: \(title.trimmingCharacters(in: .whitespacesAndNewlines))",
            "",
            "Steps to reproduce:",
            steps.trimmingCharacters(in: .whitespacesAndNewlines),
            "",
            "Expected result:",
            expected.trimmingCharacters(in: .whitespacesAndNewlines),
            "",
            "Actual result:",
            actual.trimmingCharacters(in: .whitespacesAndNewlines),
            "",
            "Additional details:",
            additionalDetails.trimmingCharacters(in: .whitespacesAndNewlines),
            "",
            DeviceInformationSnapshot.current().copyText
        ].joined(separator: "\n")
    }

    private var canShare: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !actual.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            Section {
                Text("Found a bug? Send the VANTA team a report. Clear reproduction steps help us identify and fix issues faster.")
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
            Section("Issue") {
                TextField("Short description", text: $title)
                TextField("Steps to reproduce", text: $steps, axis: .vertical)
                    .lineLimit(3...6)
                TextField("What did you expect?", text: $expected, axis: .vertical)
                    .lineLimit(2...4)
                TextField("What actually happened?", text: $actual, axis: .vertical)
                    .lineLimit(3...6)
                TextField("Additional details or redacted logs (optional)", text: $additionalDetails, axis: .vertical)
                    .lineLimit(2...5)
            }
            Section("Diagnostics") {
                LabeledContent("App version", value: AppVersion.display)
                LabeledContent("Device", value: UIDevice.current.model)
                Text("The report includes the resolved device model, iOS version, installed RAM, storage and thermal diagnostics. It is not uploaded automatically.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
            }
            Section {
                ShareLink(item: reportText) {
                    Label("Share Bug Report", systemImage: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .disabled(!canShare)
                .tint(VANTATheme.cyan)
                Text("Choose Mail, Messages, or another installed app from the iOS share sheet. Remove passwords, private URLs and personal information from logs before sharing.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Report a Bug")
        .navigationBarTitleDisplayMode(.inline)
        .preference(key: RootNavigationDepthKey.self, value: 1)
    }
}
