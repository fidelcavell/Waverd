//
//  SidebarView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 05/06/26.
//

import SwiftUI

// MARK: - Main Dashboard Container
struct SidebarView: View {
    @StateObject private var viewModel = SidebarViewModel()
    
    var body: some View {
        // MARK: - Root Window Container
        // Wrapping in a ZStack allows overlays to cover the entire application window bounds
        ZStack {
            NavigationSplitView {
                // MARK: - Left Side [Sidebar Pane]
                VStack(alignment: .leading, spacing: 0) {
                    List(selection: $viewModel.selection) {
                        Section {
                            NavigationLink(value: SidebarItem.home) {
                                HStack(spacing: 8) {
                                    Image(systemName: Icon.home)
                                        .font(.title3Regular)
                                    Text("Home")
                                        .font(.bodyRegular)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        
                        // Dynamic Presentation List
                        Section {
                            ForEach(viewModel.presentations) { presentation in
                                NavigationLink(value: SidebarItem.presentation(presentation.id)) {
                                    HStack(spacing: 8) {
                                        Image(systemName: presentation.iconName)
                                            .font(.title3Regular)
                                        Text(presentation.name)
                                            .font(.bodyRegular)
                                    }
                                    .padding(.vertical, 4)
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
                NavigationStack {
                    ZStack {
                        Color(NSColor.windowBackgroundColor)
                            .ignoresSafeArea()
                        
                        Group {
                            switch viewModel.selection {
                            case .home:
                                HomeView()
                            case .presentation(let id):
                                if let activeFolder = viewModel.presentations.first(where: { $0.id == id }) {
                                    // [TODO] - Replace with PresentationDetailView(id: UUID) -> Selected based on stored presentation id
                                    WorkspaceView(title: activeFolder.name)
                                }
                            case .none:
                                Text("Select an item")
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            
        }
        .frame(minWidth: 1000, minHeight: 650)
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
    SidebarView()
}
