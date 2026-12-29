import SwiftUI
import SwiftData

struct TranscriptionHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var searchText = ""
    @State private var expandedTranscription: Transcription?
    @State private var selectedTranscriptions: Set<Transcription> = []
    @State private var showDeleteConfirmation = false
    @State private var isViewCurrentlyVisible = false
    @State private var showAnalysisView = false
    
    private let exportService = MindmicCSVExportService()
    
    // Pagination states
    @State private var displayedTranscriptions: [Transcription] = []
    @State private var isLoading = false
    @State private var hasMoreContent = true
    
    // Cursor-based pagination - track the last timestamp
    @State private var lastTimestamp: Date?
    private let pageSize = 20
    
    @Query(Self.createLatestTranscriptionIndicatorDescriptor()) private var latestTranscriptionIndicator: [Transcription]
    
    // Static function to create the FetchDescriptor for the latest transcription indicator
    private static func createLatestTranscriptionIndicatorDescriptor() -> FetchDescriptor<Transcription> {
        var descriptor = FetchDescriptor<Transcription>(
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return descriptor
    }
    
    // Cursor-based query descriptor
    private func cursorQueryDescriptor(after timestamp: Date? = nil) -> FetchDescriptor<Transcription> {
        var descriptor = FetchDescriptor<Transcription>(
            sortBy: [SortDescriptor(\Transcription.timestamp, order: .reverse)]
        )
        
        // Build the predicate based on search text and timestamp cursor
        if let timestamp = timestamp {
            if !searchText.isEmpty {
                descriptor.predicate = #Predicate<Transcription> { transcription in
                    (transcription.text.localizedStandardContains(searchText) ||
                    (transcription.enhancedText?.localizedStandardContains(searchText) ?? false)) &&
                    transcription.timestamp < timestamp
                }
            } else {
                descriptor.predicate = #Predicate<Transcription> { transcription in
                    transcription.timestamp < timestamp
                }
            }
        } else if !searchText.isEmpty {
            descriptor.predicate = #Predicate<Transcription> { transcription in
                transcription.text.localizedStandardContains(searchText) ||
                (transcription.enhancedText?.localizedStandardContains(searchText) ?? false)
            }
        }
        
        descriptor.fetchLimit = pageSize
        return descriptor
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        InkHeader("History", art: .sheets)
                        
                        // The search field stays on top while the entries scroll
                        Section {
                            if displayedTranscriptions.isEmpty && !isLoading {
                                emptyStateView
                            } else {
                                entries
                            }
                        } header: {
                            searchBar
                        }
                    }
                    // Add bottom padding to ensure content is not hidden by the toolbar when visible
                    .padding(.bottom, selectedTranscriptions.isEmpty ? 32 : 104)
                }
                .inkScroll()
                .onChange(of: expandedTranscription) { old, new in
                    if let transcription = new {
                        proxy.scrollTo(transcription, anchor: nil)
                    }
                }
            }
            
            // Selection toolbar as an overlay
            if !selectedTranscriptions.isEmpty {
                selectionToolbar
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: selectedTranscriptions.isEmpty)
        .background(Ink.paper)
        .clipped()
        .inkAlert(
            "Delete Selected Items?",
            message: "This action cannot be undone. Are you sure you want to delete \(selectedTranscriptions.count) item\(selectedTranscriptions.count == 1 ? "" : "s")?",
            isPresented: $showDeleteConfirmation,
            actions: [.cancel, InkAlertAction("Delete", .destructive, icon: .trash) { deleteSelectedTranscriptions() }]
        )
        .inkSheet(isPresented: $showAnalysisView) {
            if !selectedTranscriptions.isEmpty {
                PerformanceAnalysisView(transcriptions: Array(selectedTranscriptions)) { showAnalysisView = false }
            }
        }
        .onAppear {
            isViewCurrentlyVisible = true
            Task {
                await loadInitialContent()
            }
        }
        .onDisappear {
            isViewCurrentlyVisible = false
        }
        .onChange(of: searchText) { _, _ in
            Task {
                await resetPagination()
                await loadInitialContent()
            }
        }
        // Improved change detection for new transcriptions
        .onChange(of: latestTranscriptionIndicator.first?.id) { oldId, newId in
            guard isViewCurrentlyVisible else { return } // Only proceed if the view is visible

            // Check if a new transcription was added or the latest one changed
            if newId != oldId {
                // Only refresh if we're on the first page (no pagination cursor set)
                // or if the view is active and new content is relevant.
                if lastTimestamp == nil {
                    Task {
                        await resetPagination()
                        await loadInitialContent()
                    }
                } else {
                    // Reset pagination to show the latest content
                    Task {
                        await resetPagination()
                        await loadInitialContent()
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private var entries: some View {
        ForEach(displayedTranscriptions) { transcription in
            TranscriptionCard(
                transcription: transcription,
                isExpanded: expandedTranscription == transcription,
                isSelected: selectedTranscriptions.contains(transcription),
                onDelete: { deleteTranscription(transcription) },
                onToggleSelection: { toggleSelection(transcription) },
                onToggleExpansion: { toggleExpansion(transcription) }
            )
            .frame(maxWidth: 1000, alignment: .leading)
            .id(transcription) // Using the object as its own ID
            .onTapGesture { toggleExpansion(transcription) }
        }
        
        if hasMoreContent && !displayedTranscriptions.isEmpty {
            HStack(spacing: 14) {
                InkButton(isLoading ? "Loading..." : "Load More", kind: .outlined) {
                    loadMoreContent()
                }
                .disabled(isLoading)
                if isLoading { InkBusyDots() }
            }
            .padding(.horizontal, 36)
            .padding(.top, 20)
        }
    }
    
    private func toggleExpansion(_ transcription: Transcription) {
        withAnimation(.easeInOut(duration: 0.2)) {
            if expandedTranscription == transcription {
                expandedTranscription = nil
            } else {
                expandedTranscription = transcription
            }
        }
    }
    
    private var searchBar: some View {
        InkField("Search transcriptions", text: $searchText, icon: .search)
            .frame(maxWidth: 928)
            .padding(.horizontal, 36)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.paper)
    }
    
    private var emptyStateView: some View {
        InkEmpty("No transcriptions", "found") {
            Text("Your history will appear here").ink(18, line: 25)
        }
        .frame(maxWidth: 928)
        .padding(.horizontal, 36)
    }
    
    private var selectionToolbar: some View {
        HStack(spacing: 10) {
            Text("\(selectedTranscriptions.count) selected")
                .ink(22, .heavy, tracking: -0.03, line: 28)
            
            Spacer()
            
            InkButton("Analyze", icon: .bars, kind: .onInk, size: .medium) {
                showAnalysisView = true
            }
            
            InkButton("Export", icon: .save, kind: .onInk, size: .medium) {
                exportService.exportTranscriptionsToCSV(transcriptions: Array(selectedTranscriptions))
            }
            
            InkButton("Delete", icon: .trash, kind: .onInk, size: .medium) {
                showDeleteConfirmation = true
            }
            
            Group {
                if selectedTranscriptions.count < displayedTranscriptions.count {
                    Button("Select All") {
                        Task {
                            await selectAllTranscriptions()
                        }
                    }
                } else {
                    Button("Deselect All") {
                        selectedTranscriptions.removeAll()
                    }
                }
            }
            .buttonStyle(InkLinkStyle(color: Ink.onInk))
            .padding(.leading, 8)
        }
        .foregroundStyle(Ink.onInk)
        .padding(.leading, 36)
        .padding(.trailing, 24)
        .frame(height: 72)
        .frame(maxWidth: .infinity)
        .background(Ink.ink)
    }
    
    private func loadInitialContent() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            // Reset cursor
            lastTimestamp = nil
            
            // Fetch initial page without a cursor
            let items = try modelContext.fetch(cursorQueryDescriptor())
            
            await MainActor.run {
                displayedTranscriptions = items
                // Update cursor to the timestamp of the last item
                lastTimestamp = items.last?.timestamp
                // If we got fewer items than the page size, there are no more items
                hasMoreContent = items.count == pageSize
            }
        } catch {
            print("Error loading transcriptions: \(error)")
        }
    }
    
    private func loadMoreContent() {
        guard !isLoading, hasMoreContent, let lastTimestamp = lastTimestamp else { return }
        
        Task {
            isLoading = true
            defer { isLoading = false }
            
            do {
                // Fetch next page using the cursor
                let newItems = try modelContext.fetch(cursorQueryDescriptor(after: lastTimestamp))
                
                await MainActor.run {
                    // Append new items to the displayed list
                    displayedTranscriptions.append(contentsOf: newItems)
                    // Update cursor to the timestamp of the last new item
                    self.lastTimestamp = newItems.last?.timestamp
                    // If we got fewer items than the page size, there are no more items
                    hasMoreContent = newItems.count == pageSize
                }
            } catch {
                print("Error loading more transcriptions: \(error)")
            }
        }
    }
    
    private func resetPagination() async {
        await MainActor.run {
            displayedTranscriptions = []
            lastTimestamp = nil
            hasMoreContent = true
            isLoading = false
        }
    }
    
    private func deleteTranscription(_ transcription: Transcription) {
        // First delete the audio file if it exists
        if let urlString = transcription.audioFileURL,
           let url = URL(string: urlString) {
            try? FileManager.default.removeItem(at: url)
        }
        
        modelContext.delete(transcription)
        if expandedTranscription == transcription {
            expandedTranscription = nil
        }
        
        // Remove from selection if selected
        selectedTranscriptions.remove(transcription)
        
        // Refresh the view
        Task {
            try? await modelContext.save()
            await loadInitialContent()
        }
    }
    
    private func deleteSelectedTranscriptions() {
        // Delete audio files and transcriptions
        for transcription in selectedTranscriptions {
            if let urlString = transcription.audioFileURL,
               let url = URL(string: urlString) {
                try? FileManager.default.removeItem(at: url)
            }
            modelContext.delete(transcription)
            if expandedTranscription == transcription {
                expandedTranscription = nil
            }
        }
        
        // Clear selection
        selectedTranscriptions.removeAll()
        
        // Save changes and refresh
        Task {
            try? await modelContext.save()
            await loadInitialContent()
        }
    }
    
    private func toggleSelection(_ transcription: Transcription) {
        if selectedTranscriptions.contains(transcription) {
            selectedTranscriptions.remove(transcription)
        } else {
            selectedTranscriptions.insert(transcription)
        }
    }
    
    // Modified function to select all transcriptions in the database
    private func selectAllTranscriptions() async {
        do {
            // Create a descriptor without pagination limits to get all IDs
            var allDescriptor = FetchDescriptor<Transcription>()
            
            // Apply search filter if needed
            if !searchText.isEmpty {
                allDescriptor.predicate = #Predicate<Transcription> { transcription in
                    transcription.text.localizedStandardContains(searchText) ||
                    (transcription.enhancedText?.localizedStandardContains(searchText) ?? false)
                }
            }
            
            // For better performance, only fetch the IDs
            allDescriptor.propertiesToFetch = [\.id]
            
            // Fetch all matching transcriptions
            let allTranscriptions = try modelContext.fetch(allDescriptor)
            
            // Create a set of all visible transcriptions for quick lookup
            let visibleIds = Set(displayedTranscriptions.map { $0.id })
            
            // Add all transcriptions to the selection
            await MainActor.run {
                // First add all visible transcriptions directly
                selectedTranscriptions = Set(displayedTranscriptions)
                
                // Then add any non-visible transcriptions by ID
                for transcription in allTranscriptions {
                    if !visibleIds.contains(transcription.id) {
                        selectedTranscriptions.insert(transcription)
                    }
                }
            }
        } catch {
            print("Error selecting all transcriptions: \(error)")
        }
    }
}
