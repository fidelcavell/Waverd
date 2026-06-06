//
//  BaseSidebarView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 05/06/26.
//

import SwiftUI

// [TEMPORARY] -  Presentation Model
struct PresentationFolder: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var iconName: String = "folder"
}

// MARK: - Main Dashboard Container
struct BaseSidebarView: View {
    // Controls onboarding visibility overlay
    @State private var showOnboarding: Bool = true
    
    // Sidebar Navigation State Tracking
    @State private var isHomeSelected: Bool = true
    @State private var selectedPresentationID: UUID? = nil
    
    // [TEMPORARY] - Dynamic Presentation Array
    @State private var presentations: [PresentationFolder] = [
        PresentationFolder(name: "Biodiesel Nuklir"),
        PresentationFolder(name: "Balon Energi")
    ]
    
    var body: some View {
        // MARK: - Root Window Container
        // Wrapping in a ZStack allows overlays to cover the entire application window bounds
        ZStack {
            NavigationSplitView {
                // MARK: - Left Side [Sidebar Pane]
                VStack(alignment: .leading, spacing: 0) {
                    List {
                        Section {
                            HStack(spacing: 8) {
                                Image(systemName: Icons.home)
                                    .font(.title3Regular)
                                    .foregroundColor(isHomeSelected ? .Brand.primary : .gray)
                                Text("Home")
                                    .foregroundColor(isHomeSelected ? .Brand.primary : .gray)
                                    .font(.bodyRegular)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(isHomeSelected ? Color.secondary.opacity(0.15) : Color.clear)
                            .cornerRadius(Radius.mediumCornerSize)
                            .onTapGesture {
                                isHomeSelected = true
                                selectedPresentationID = nil
                            }
                        }
                        
                        // Dynamic Presentation List
                        Section {
                            ForEach(presentations) { presentation in
                                HStack(spacing: 8) {
                                    Image(systemName: presentation.iconName)
                                        .font(.title3Regular)
                                        .foregroundColor(selectedPresentationID == presentation.id ? .primary : .gray)
                                    Text(presentation.name)
                                        .font(.bodyRegular)
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(selectedPresentationID == presentation.id ? Color.secondary.opacity(0.15) : Color.clear)
                                .cornerRadius(Radius.mediumCornerSize)
                                .onTapGesture {
                                    isHomeSelected = false
                                    selectedPresentationID = presentation.id
                                }
                            }
                        } header: {
                            Text("List Presentasi")
                                .font(.bodySemibold)
                                .foregroundColor(.gray)
                                .padding(.bottom, 4)
                        }
                    }
                    .listStyle(.sidebar)
                    
                    Spacer()
                    
                    // [TEMPORARY] - Dummy Footer Profile Section
                    Divider()
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Color.indigo)
                            .frame(width: 32, height: 32)
                            .overlay(
                                Text("FC")
                                    .font(.bodySemibold)
                                    .foregroundColor(.white)
                            )
                        
                        Text("Fidel Cavell")
                            .font(.bodySemibold)
                        Spacer()
                    }
                    .padding(.all, 16)
                }
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
                
            } detail: {
                // MARK: - Right Side [Main Workspace Content]
                ZStack {
                    Color(NSColor.windowBackgroundColor)
                        .ignoresSafeArea()
                    
                    Group {
                        if isHomeSelected {
                            // [TODO] - Replace with actual HomeView()
                            HomeDashboardView()
                            
                        } else if let activeFolder = presentations.first(where: { $0.id == selectedPresentationID }) {
                            
                            // [TODO] - Replace with PresentationDetailView(id: UUID) -> Selected based on stored presentation id
                            WorkspaceView(title: activeFolder.name)
                        }
                    }
                }
            }
            
            // Onboarding Window Sheet Layer
            if showOnboarding {
                // Full Screen Absolute Backdrop Blackout Mask
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        showOnboarding = false
                    }
                
                OnboardingView()
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: showOnboarding)
        .frame(minWidth: 1000, minHeight: 650)
    }
}

// MARK: - [TEMPORARY DUMMY] Mock Empty/State Dashboard Home Canvas Layout View
struct HomeDashboardView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("FillerGoneGone")
                    .font(.system(size: 26, weight: .bold))
                    .padding(.top, 16)
                
                HStack(alignment: .top, spacing: 24) {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Latihan Berlangsung")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.gray)
                        
                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Pitching Client")
                                        .font(.title2).bold()
                                    Text("26 May 2026")
                                        .font(.caption).foregroundColor(.gray)
                                }
                                Spacer()
                            }
                            
                            VStack(spacing: 12) {
                                mockStatRow(title: "Definisi", badgeText: "Baik", badgeColor: .green, total: "3 Filler")
                                mockStatRow(title: "Kekurangan", badgeText: "Perlu Latihan", badgeColor: .red, total: "13 Filler")
                                mockStatRow(title: "Kelebihan", badgeText: "Perlu Latihan", badgeColor: .red, total: "28 Filler")
                            }
                            .padding(.top, 8)
                            
                            Button(action: {}) {
                                Text("Lanjutkan Latihan")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.black.opacity(0.8))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 34)
                                    .background(Color.green.opacity(0.2))
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 8)
                        }
                        .padding(24)
                        .background(Color.white)
                        .cornerRadius(16)
                        .shadow(color: .black.opacity(0.02), radius: 10, x: 0, y: 4)
                        
                        // Performance Summary Group Card
                        Text("Ringkasan Performa")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.gray)
                            .padding(.top, 8)
                        
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Dalam 7 hari terakhir")
                                .font(.caption).foregroundColor(.gray)
                            
                            HStack(spacing: 16) {
                                summaryBlock(title: "Rata-Rata Filler", score: "12", compare: "vs minggu lalu", titleColor: .green)
                                summaryBlock(title: "Latihan Selesai", score: "10", compare: "Total sesi latihan", titleColor: .green)
                            }
                            
                            Text("Terus latihan terus berkembang!")
                                .font(.system(size: 15, weight: .medium))
                                .padding(.top, 8)
                        }
                        .padding(24)
                        .background(Color.white)
                        .cornerRadius(16)
                        .shadow(color: .black.opacity(0.02), radius: 10, x: 0, y: 4)
                    }
                    .frame(maxWidth: .infinity)
                    
                    // Right Column Completed Cards Block List Section
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Latihan Selesai")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.gray)
                        
                        VStack(spacing: 12) {
                            completedSessionCard()
                            completedSessionCard()
                            completedSessionCard()
                        }
                    }
                    .frame(width: 320)
                }
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 40)
        }
    }
    
    @ViewBuilder
    private func mockStatRow(title: String, badgeText: String, badgeColor: Color, total: String) -> some View {
        HStack {
            Text(title)
                .font(.body)
            Spacer()
            
            Text(badgeText)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(badgeColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(badgeColor.opacity(0.1))
                .cornerRadius(6)
            
            Text(total)
                .font(.subheadline)
                .foregroundColor(.gray)
                .frame(width: 70, alignment: .trailing)
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.gray.opacity(0.6))
        }
        .padding(.vertical, 4)
    }
    
    @ViewBuilder
    private func summaryBlock(title: String, score: String, compare: String, titleColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(titleColor)
            Text(score)
                .font(.system(size: 28, weight: .bold))
            Text(compare)
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(NSColor.windowBackgroundColor).opacity(0.5))
        .cornerRadius(12)
    }
    
    @ViewBuilder
    private func completedSessionCard() -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("Biodiesel Nuklir AB").font(.system(size: 12, weight: .bold))
                    Text("26 May 2026").font(.system(size: 10)).foregroundColor(.gray)
                }
                Text("15 Fillers → 5 Fillers")
                    .font(.system(size: 14, weight: .bold))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("PROGRESS").font(.system(size: 9)).foregroundColor(.gray)
                Text("↑ 71%").font(.system(size: 13, weight: .bold)).foregroundColor(.green)
            }
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.gray.opacity(0.5))
                .padding(.leading, 4)
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.01), radius: 5, x: 0, y: 2)
    }
}

// MARK: - [TEMPORARY DUMMY] Dynamic Navigation Fallback View Container
struct WorkspaceView: View {
    var title: String
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "folder.fill")
                .font(.system(size: 40))
                .foregroundColor(.gray.opacity(0.4))
            
            Text(title)
                .font(.title2).bold()
            
            Text("Workspace Environment Canvas [DUMMY]")
                .foregroundColor(.gray)
        }
    }
}

// MARK: - Preview Block
#Preview {
    BaseSidebarView()
}
