//
//  PrivacyPermissionModal.swift
//  PresentationCoach
//
//  Created by habil on 09/06/26.
//

import SwiftUI

struct PrivacyPermissionsModal: View {
    let onDismiss: () -> Void
    @StateObject private var permissionsManager = PermissionsManager.shared

    var body: some View {
        VStack(spacing: 34) {
            // Header Section
            VStack(spacing: 16) {
                Image(systemName: "shield")
                    .font(.system(size: 40))
                    .foregroundStyle(.white)
                    .frame(width: 80, height: 80)
                    .background(Color.Brand.primary, in: RoundedRectangle(cornerRadius: 16))

                Text("Your Privacy is Our Priority")
                    .font(.largeTitleRegular)
                    .foregroundStyle(Color.Text.onDefault)

                Text("We never store or analyze your slide content. We only detect\npresentation state changes to align your speech with your presentation.")
                    .font(.title3Regular)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Permissions Section
            VStack(alignment: .leading, spacing: 12) {
                Text("Required Permissions")
                    .font(.title2Semibold)
                    .foregroundStyle(Color.Text.onDefault)
                    .padding(.bottom, 4)

                PermissionRow(
                    icon: "play.tv",
                    title: "Keynote Access",
                    description: "Needed to detect slide changes and presentation mode automatically",
                    isGranted: Binding(
                        get: { permissionsManager.hasKeynoteAccess },
                        set: { _ in
                            Task {
                                await permissionsManager.requestKeynoteAccess()
                            }
                        }
                    )
                )

                PermissionRow(
                    icon: "mic",
                    title: "Microphone Access",
                    description: "Needed to capture and analyze your voice during practice sessions.",
                    isGranted: Binding(
                        get: { permissionsManager.hasMicrophoneAccess },
                        set: { _ in
                            Task {
                                await permissionsManager.requestMicrophoneAccess()
                            }
                        }
                    )
                )
            }
            .padding(.top, 10)
            
            // Cards Section
            VStack(alignment: .leading) {
                Text("With Keynote Access, We Can Detect")
                    .font(.title2Semibold)
                    .foregroundStyle(Color.Text.onDefault)
                    .padding(.vertical, 16)
                
                HStack(spacing: 20) {
                    FeatureCard(
                        icon: "play.circle",
                        title: "Presentation Started",
                        description: "We detect when you\nenter Presentation Mode"
                    )
                    FeatureCard(
                        icon: "flag",
                        title: "Slide Changed",
                        description: "We track your slide\nchanges automatically"
                    )
                    FeatureCard(
                        icon: "pause.circle",
                        title: "Presentation Paused",
                        description: "We detect when you exit\npresentation mode"
                    )
                }
            }

            // Bottom Button
            Button(action: onDismiss) {
                Text("Got it, let's practice!")
                    .font(.bodySemibold)
                    .foregroundStyle(.white)
                    .frame(width: 320, height: 44)
                    .background(
                        Capsule()
                            .fill(Color.Brand.primary)
                    )
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
            .opacity((permissionsManager.hasKeynoteAccess && permissionsManager.hasMicrophoneAccess) ? 1.0 : 0.0)
            .disabled(!(permissionsManager.hasKeynoteAccess && permissionsManager.hasMicrophoneAccess))
        }
        .padding(.horizontal, 54)
        .padding(.vertical, 44)
        .frame(width: 900)
        .background(
            RoundedRectangle(cornerRadius: Radius.largeCornerSize)
                .fill(Color.Surface.background)
        )
        .onAppear {
            permissionsManager.checkStatuses()
        }
        .alert("Keynote Not Installed", isPresented: $permissionsManager.showKeynoteNotInstalledAlert) {
            Button("OK", role: .cancel) { }
            Button("Open App Store") {
                if let url = URL(string: "itms-apps://itunes.apple.com/app/id361285480") {
                    NSWorkspace.shared.open(url)
                }
            }
        } message: {
            Text("Please install Apple Keynote from the App Store to use Presentation Coach.")
        }
    }
}

private struct FeatureCard: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(Color.Brand.primary)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.bodyBold)
                    .foregroundStyle(Color.Text.onDefault)

                Text(description)
                    .font(.bodyRegular)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 250, height: 100, alignment: .center)
        .background(
            RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                .fill(Color(.controlBackgroundColor))
        )
    }
}

private struct PermissionRow: View {
    let icon: String
    let title: String
    let description: String
    @Binding var isGranted: Bool

    var body: some View {
        HStack(spacing: 20) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(Color.Brand.primary)
                .frame(width: 44, height: 44)
                .background(Color.Brand.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.bodySemibold)
                    .foregroundStyle(Color.Text.onDefault)
                Text(description)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("", isOn: $isGranted)
                .toggleStyle(.switch)
                .tint(.green)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                .fill(Color(.controlBackgroundColor))
        )
    }
}

#Preview {
    PrivacyPermissionsModal {}
        .padding()
}
