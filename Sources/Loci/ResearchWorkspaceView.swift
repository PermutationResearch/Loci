import SwiftUI

private enum ResearchWorkspaceTab: String, CaseIterable, Identifiable {
    case board = "Board"
    case timeline = "Timeline"
    case analysis = "IAIF"

    var id: String { rawValue }
}

private struct WorkspaceCreationRequest: Identifiable {
    var id = UUID()
    var kind: ResearchWorkspaceKind
    var template: CreativeBoardTemplate?
}

private struct ClaimEditorRequest: Identifiable {
    var id = UUID()
    var claim: ResearchClaim?
}

struct ResearchWorkspaceView: View {
    @Bindable var store: LibraryStore
    @State private var creationRequest: WorkspaceCreationRequest?
    @State private var claimEditorRequest: ClaimEditorRequest?
    @State private var activeTab: ResearchWorkspaceTab = .board
    @State private var isShowingSourcePicker = false
    @State private var isShowingEventEditor = false
    @State private var selectedClaimID: UUID?
    @State private var selectedSourceID: UUID?
    @State private var selectedRelation: ClaimSourceRelation = .contextual
    @State private var analysisMode: ResearchAnalysisMode = .firstPrinciples
    @State private var isAnalyzing = false
    @State private var analysisError: String?

    private var workspaceSnapshot: ResearchWorkspaceSnapshot? {
        store.researchSnapshot
    }

    var body: some View {
        HStack(spacing: 0) {
            workspaceList
                .frame(width: 232)
            Rectangle()
                .fill(LociColor.hairline)
                .frame(width: 1)

            if let workspaceSnapshot {
                workspaceContent(workspaceSnapshot)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                emptyWorkspaceState
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(LociColor.surface)
        .onAppear {
            if store.selectedResearchWorkspaceID == nil {
                store.selectResearchWorkspace(store.researchWorkspaces.first?.id)
            }
        }
        .sheet(item: $creationRequest) { request in
            WorkspaceNameSheet(request: request) { name in
                store.createResearchWorkspace(name: name, kind: request.kind, template: request.template)
            }
        }
        .sheet(item: $claimEditorRequest) { request in
            ResearchClaimEditorSheet(claim: request.claim) { content, category in
                if let claim = request.claim {
                    store.updateResearchClaim(claim, content: content, category: category)
                } else {
                    store.addResearchClaim(content: content, category: category)
                }
            }
        }
        .sheet(isPresented: $isShowingSourcePicker) {
            ResearchSourcePickerSheet(store: store)
        }
        .sheet(isPresented: $isShowingEventEditor) {
            InvestigationEventSheet(sources: workspaceSnapshot?.sources ?? []) { title, detail, date, sourceID in
                store.addInvestigationEvent(title: title, detail: detail, occurredAt: date, sourceID: sourceID)
            }
        }
        .alert("Research workspace", isPresented: anyErrorBinding) {
            Button("OK", role: .cancel) {
                store.researchStorageError = nil
                analysisError = nil
            }
        } message: {
            Text(analysisError ?? store.researchStorageError ?? "")
        }
    }

    private var workspaceList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("WORKSPACES")
                    .font(LociFont.label)
                    .tracking(0.35)
                    .foregroundStyle(LociColor.inkTertiary)
                Spacer()
                Menu {
                    Button("Research workspace", systemImage: "point.3.connected.trianglepath.dotted") {
                        creationRequest = WorkspaceCreationRequest(kind: .research)
                    }
                    Divider()
                    Section("Creative boards") {
                        ForEach(CreativeBoardTemplate.allCases) { template in
                            Button(template.title, systemImage: template.symbol) {
                                creationRequest = WorkspaceCreationRequest(kind: .creative, template: template)
                            }
                        }
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LociColor.inkSecondary)
                        .frame(width: 28, height: 28)
                        .background(LociColor.surfaceRecessed, in: Circle())
                }
                .menuStyle(.borderlessButton)
                .help("Create a workspace")
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 12)

            if store.researchWorkspaces.isEmpty {
                Text("Your research and creative boards will appear here.")
                    .font(LociFont.caption)
                    .foregroundStyle(LociColor.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 3) {
                        ForEach(store.researchWorkspaces) { workspace in
                            Button {
                                store.selectResearchWorkspace(workspace.id)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: workspace.template?.symbol ?? "point.3.connected.trianglepath.dotted")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(workspace.kind == .creative ? LociColor.accent : LociColor.inkSecondary)
                                        .frame(width: 20)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(workspace.name)
                                            .font(LociFont.caption)
                                            .foregroundStyle(LociColor.ink)
                                            .lineLimit(1)
                                        Text(workspace.kind == .creative ? "Creative board" : "Research")
                                            .font(LociFont.label)
                                            .foregroundStyle(LociColor.inkTertiary)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                                .background(
                                    store.selectedResearchWorkspaceID == workspace.id
                                        ? LociColor.surfaceRecessed
                                        : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(workspace.name), \(workspace.kind == .creative ? "creative board" : "research workspace")")
                        }
                    }
                    .padding(.horizontal, 10)
                }
                .scrollIndicators(.hidden)
            }

            Spacer(minLength: 10)
            Text("Stored in this library")
                .font(LociFont.label)
                .foregroundStyle(LociColor.inkFaint)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
        }
        .background(LociColor.surface)
    }

    @ViewBuilder
    private func workspaceContent(_ snapshot: ResearchWorkspaceSnapshot) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(snapshot.workspace.name)
                        .font(LociFont.title)
                        .foregroundStyle(LociColor.ink)
                        .lineLimit(1)
                    Text(snapshot.workspace.template?.title ?? "Source-grounded workspace")
                        .font(LociFont.caption)
                        .foregroundStyle(LociColor.inkTertiary)
                }
                Spacer(minLength: 12)
                Picker("Workspace view", selection: $activeTab) {
                    ForEach(ResearchWorkspaceTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 252)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)

            Rectangle().fill(LociColor.hairline).frame(height: 1)

            if let template = snapshot.workspace.template {
                Text(template.brief)
                    .font(LociFont.caption)
                    .foregroundStyle(LociColor.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
            }

            switch activeTab {
            case .board:
                board(snapshot)
            case .timeline:
                investigationTimeline(snapshot)
            case .analysis:
                analysis(snapshot)
            }
        }
    }

    private func board(_ snapshot: ResearchWorkspaceSnapshot) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Label("\(snapshot.claims.count) claims", systemImage: "text.quote")
                Label("\(snapshot.sources.count) sources", systemImage: "doc.text")
                Spacer()
                Picker("Evidence relationship", selection: $selectedRelation) {
                    ForEach(ClaimSourceRelation.allCases) { relation in
                        Text(relation.title).tag(relation)
                    }
                }
                .frame(width: 132)
                Button {
                    guard let claim = snapshot.claims.first(where: { $0.id == selectedClaimID }),
                          let source = snapshot.sources.first(where: { $0.id == selectedSourceID }) else { return }
                    store.linkResearchClaim(claim, to: source, relation: selectedRelation)
                } label: {
                    Label("Link selected", systemImage: "link")
                }
                .disabled(selectedClaimID == nil || selectedSourceID == nil)
                Button {
                    isShowingSourcePicker = true
                } label: {
                    Label("Add source", systemImage: "plus")
                }
                Button {
                    addClaim()
                } label: {
                    Label("Add claim", systemImage: "plus")
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }
            .font(LociFont.caption)
            .foregroundStyle(LociColor.inkSecondary)
            .buttonStyle(.bordered)
            .controlSize(.small)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            ResearchBoardCanvas(
                claims: snapshot.claims,
                sources: snapshot.sources,
                links: snapshot.links,
                onMoveClaim: store.moveResearchClaim,
                onMoveSource: store.moveResearchSource,
                selectedClaimID: selectedClaimID,
                selectedSourceID: selectedSourceID,
                onSelectClaim: { selectedClaimID = $0 },
                onSelectSource: { selectedSourceID = $0 },
                onEditClaim: { claimEditorRequest = ClaimEditorRequest(claim: $0) }
            )
        }
    }

    private func investigationTimeline(_ snapshot: ResearchWorkspaceSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Investigation timeline")
                        .font(LociFont.title)
                        .foregroundStyle(LociColor.ink)
                    Text("Events and source checks for this workspace only.")
                        .font(LociFont.caption)
                        .foregroundStyle(LociColor.inkTertiary)
                }
                Spacer()
                Button {
                    isShowingEventEditor = true
                } label: {
                    Label("Add event", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .tint(LociColor.ink)
                .controlSize(.small)
            }
            .padding(20)

            Rectangle().fill(LociColor.hairline).frame(height: 1)

            if snapshot.events.isEmpty {
                ContentUnavailableView(
                    "No investigation events",
                    systemImage: "calendar",
                    description: Text("Record a source check, observation, or research decision.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(snapshot.events) { event in
                            HStack(alignment: .top, spacing: 14) {
                                VStack(spacing: 0) {
                                    Circle().fill(LociColor.accent).frame(width: 8, height: 8)
                                    Rectangle().fill(LociColor.hairline).frame(width: 1)
                                }
                                .frame(width: 8)
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(event.title)
                                            .font(LociFont.body.weight(.semibold))
                                            .foregroundStyle(LociColor.ink)
                                        Spacer()
                                        Text(event.occurredAt.formatted(date: .abbreviated, time: .shortened))
                                            .font(LociFont.label)
                                            .foregroundStyle(LociColor.inkTertiary)
                                    }
                                    if !event.detail.isEmpty {
                                        Text(event.detail)
                                            .font(LociFont.caption)
                                            .foregroundStyle(LociColor.inkSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    if let sourceID = event.sourceID,
                                       let source = snapshot.sources.first(where: { $0.id == sourceID }) {
                                        Label(source.title, systemImage: "link")
                                            .font(LociFont.label)
                                            .foregroundStyle(LociColor.accent)
                                    }
                                }
                                .padding(.bottom, 18)
                            }
                            .padding(.horizontal, 22)
                            .padding(.top, 16)
                        }
                    }
                }
            }
        }
    }

    private func analysis(_ snapshot: ResearchWorkspaceSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("IAIF analysis")
                        .font(LociFont.title)
                        .foregroundStyle(LociColor.ink)
                    Text("Runs only when you ask, using Ollama on this Mac.")
                        .font(LociFont.caption)
                        .foregroundStyle(LociColor.inkTertiary)
                }
                Spacer()
                Picker("Analysis mode", selection: $analysisMode) {
                    ForEach(ResearchAnalysisMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .frame(width: 230)
                Button {
                    runAnalysis(snapshot)
                } label: {
                    if isAnalyzing {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Analyze locally", systemImage: "sparkles")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(LociColor.ink)
                .disabled(isAnalyzing)
            }

            Text("Only the claims and source excerpts shown in this workspace are sent to the local Ollama endpoint at 127.0.0.1:11434. Results are proposals, not verified evidence.")
                .font(LociFont.label)
                .foregroundStyle(LociColor.inkTertiary)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle().fill(LociColor.hairline).frame(height: 1)

            if snapshot.analyses.isEmpty {
                ContentUnavailableView(
                    "No IAIF analyses yet",
                    systemImage: "sparkles",
                    description: Text("Choose a mode and run an analysis to create a clearly labeled proposal.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(snapshot.analyses) { analysis in
                            ResearchAnalysisCard(
                                analysis: analysis,
                                sources: snapshot.sources.filter { analysis.sourceIDs.contains($0.id) },
                                onAccept: { store.acceptResearchAnalysis(analysis) },
                                onReject: { store.rejectResearchAnalysis(analysis) }
                            )
                        }
                    }
                    .padding(.vertical, 14)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var emptyWorkspaceState: some View {
        VStack(spacing: 14) {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(LociColor.inkFaint)
            Text("Create a research workspace")
                .font(LociFont.title)
                .foregroundStyle(LociColor.ink)
            Text("Collect source-linked claims, record investigation events, and keep AI proposals separate from verified evidence.")
                .font(LociFont.caption)
                .foregroundStyle(LociColor.inkTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Menu("Create workspace") {
                Button("Research workspace") {
                    creationRequest = WorkspaceCreationRequest(kind: .research)
                }
                Section("Creative boards") {
                    ForEach(CreativeBoardTemplate.allCases) { template in
                        Button(template.title) {
                            creationRequest = WorkspaceCreationRequest(kind: .creative, template: template)
                        }
                    }
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(LociColor.ink)
        }
        .padding(32)
    }

    private var anyErrorBinding: Binding<Bool> {
        Binding(
            get: { analysisError != nil || store.researchStorageError != nil },
            set: {
                if !$0 {
                    analysisError = nil
                    store.researchStorageError = nil
                }
            }
        )
    }

    private func addClaim() {
        claimEditorRequest = ClaimEditorRequest(claim: nil)
    }

    private func runAnalysis(_ snapshot: ResearchWorkspaceSnapshot) {
        guard !isAnalyzing else { return }
        isAnalyzing = true
        let mode = analysisMode
        Task { @MainActor in
            defer { isAnalyzing = false }
            do {
                let result = try await LLMWikiCompiler.analyzeResearchLocally(
                    mode: mode,
                    workspaceName: snapshot.workspace.name,
                    claims: snapshot.claims,
                    sources: snapshot.sources
                )
                let analysis = ResearchAnalysis(
                    id: UUID(),
                    workspaceID: snapshot.workspace.id,
                    mode: mode,
                    model: result.model,
                    content: result.content,
                    sourceIDs: snapshot.sources.map(\.id),
                    status: .proposed,
                    createdAt: Date(),
                    acceptedAt: nil
                )
                store.addResearchAnalysis(analysis)
            } catch {
                analysisError = error.localizedDescription
            }
        }
    }
}

private struct ResearchBoardCanvas: View {
    var claims: [ResearchClaim]
    var sources: [ResearchSource]
    var links: [ResearchClaimSourceLink]
    var onMoveClaim: (ResearchClaim, CGPoint) -> Void
    var onMoveSource: (ResearchSource, CGPoint) -> Void
    var selectedClaimID: UUID?
    var selectedSourceID: UUID?
    var onSelectClaim: (UUID) -> Void
    var onSelectSource: (UUID) -> Void
    var onEditClaim: (ResearchClaim) -> Void

    var body: some View {
        let sourcesByID = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, $0) })
        let claimsByID = Dictionary(uniqueKeysWithValues: claims.map { ($0.id, $0) })
        let farthestX = max(
            sources.map(\.boardPosition.x).max() ?? 0,
            claims.map(\.boardPosition.x).max() ?? 0
        )
        let farthestY = max(
            sources.map(\.boardPosition.y).max() ?? 0,
            claims.map(\.boardPosition.y).max() ?? 0
        )
        let canvasWidth = max(1800, farthestX + 220)
        let canvasHeight = max(1200, farthestY + 140)
        ScrollView([.horizontal, .vertical]) {
            ZStack(alignment: .topLeading) {
                LociColor.canvas
                Canvas { context, _ in
                    for link in links {
                        guard let source = sourcesByID[link.sourceID],
                              let claim = claimsByID[link.claimID] else { continue }
                        var line = Path()
                        line.move(to: CGPoint(x: source.boardPosition.x + 140, y: source.boardPosition.y))
                        line.addLine(to: CGPoint(x: claim.boardPosition.x - 170, y: claim.boardPosition.y))
                        let color: Color
                        switch link.relation {
                        case .supports: color = .green
                        case .contradicts: color = .red
                        case .contextual: color = LociColor.accent
                        }
                        context.stroke(
                            line,
                            with: .color(color.opacity(0.72)),
                            style: StrokeStyle(lineWidth: 2, dash: link.relation == .contradicts ? [6, 4] : [])
                        )
                    }
                }
                ForEach(sources) { source in
                    ResearchSourceBoardCard(
                        source: source,
                        isSelected: selectedSourceID == source.id,
                        onMove: { position in onMoveSource(source, position) },
                        onSelect: { onSelectSource(source.id) }
                    )
                    .position(source.boardPosition)
                }
                ForEach(claims) { claim in
                    ResearchClaimBoardCard(
                        claim: claim,
                        isSelected: selectedClaimID == claim.id,
                        onMove: { position in onMoveClaim(claim, position) },
                        onEdit: { onEditClaim(claim) },
                        onSelect: { onSelectClaim(claim.id) }
                    )
                    .position(claim.boardPosition)
                }
                if sources.isEmpty && claims.isEmpty {
                    VStack(spacing: 8) {
                        Text("Start with a source or a claim")
                            .font(LociFont.body.weight(.semibold))
                            .foregroundStyle(LociColor.inkSecondary)
                        Text("Drag cards to arrange them. Link claims to sources as supporting, contradicting, or contextual evidence.")
                            .font(LociFont.caption)
                            .foregroundStyle(LociColor.inkTertiary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 440)
                    }
                    .position(x: 890, y: 540)
                }
            }
            .frame(width: canvasWidth, height: canvasHeight)
        }
        .scrollIndicators(.visible)
        .accessibilityLabel("Interactive source and claim board")
    }
}

private struct ResearchSourceBoardCard: View {
    var source: ResearchSource
    var isSelected: Bool
    var onMove: (CGPoint) -> Void
    var onSelect: () -> Void
    @State private var dragOffset = CGSize.zero

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("SOURCE", systemImage: "doc.text")
                .font(LociFont.label.weight(.bold))
                .tracking(0.35)
                .foregroundStyle(LociColor.accent)
            Text(source.title)
                .font(LociFont.caption.weight(.semibold))
                .foregroundStyle(LociColor.ink)
                .lineLimit(2)
            Text(source.sourceURI)
                .font(LociFont.label)
                .foregroundStyle(LociColor.inkTertiary)
                .lineLimit(1)
                if !source.excerpt.isEmpty {
                    Text(source.excerpt)
                        .font(LociFont.label)
                        .foregroundStyle(LociColor.inkSecondary)
                        .lineLimit(3)
                }
        }
        .padding(12)
        .frame(width: 280, alignment: .leading)
        .frame(minHeight: 110)
        .background(LociColor.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? LociColor.accent : LociColor.hairline, lineWidth: isSelected ? 2 : 1)
        }
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
        .offset(dragOffset)
        .gesture(
            DragGesture()
                .onChanged { dragOffset = $0.translation }
                .onEnded { value in
                    onMove(CGPoint(
                        x: max(180, source.boardPosition.x + value.translation.width),
                        y: max(100, source.boardPosition.y + value.translation.height)
                    ))
                    dragOffset = .zero
                }
        )
        .onTapGesture(perform: onSelect)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Source: \(source.title). Select to link to a claim or drag to reposition.")
    }
}

private struct ResearchClaimBoardCard: View {
    var claim: ResearchClaim
    var isSelected: Bool
    var onMove: (CGPoint) -> Void
    var onEdit: () -> Void
    var onSelect: () -> Void
    @State private var dragOffset = CGSize.zero

    private var categoryColor: Color {
        switch claim.category {
        case .fact: .green
        case .observation: .blue
        case .interpretation: .purple
        case .hypothesis: .orange
        case .unansweredQuestion: .gray
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(claim.category.title.uppercased())
                    .font(LociFont.label.weight(.bold))
                    .tracking(0.35)
                    .foregroundStyle(categoryColor)
                if claim.isAIGenerated {
                    Text("AI-GENERATED")
                        .font(LociFont.label.weight(.bold))
                        .foregroundStyle(.purple)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(.purple.opacity(0.08), in: Capsule())
                }
                Spacer(minLength: 0)
                if claim.reviewStatus != .accepted {
                    Text(claim.reviewStatus.rawValue.uppercased())
                        .font(LociFont.label.weight(.bold))
                        .foregroundStyle(LociColor.inkTertiary)
                }
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(LociColor.inkTertiary)
                }
                .buttonStyle(.plain)
                .help("Edit claim")
            }
            Text(claim.content)
                .font(LociFont.caption)
                .foregroundStyle(LociColor.ink)
                .lineLimit(7)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(13)
        .frame(width: 340, alignment: .leading)
        .frame(minHeight: 120)
        .background(LociColor.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? LociColor.accent : categoryColor.opacity(0.30), lineWidth: isSelected ? 2 : 1)
        }
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
        .offset(dragOffset)
        .gesture(
            DragGesture()
                .onChanged { dragOffset = $0.translation }
                .onEnded { value in
                    onMove(CGPoint(
                        x: max(180, claim.boardPosition.x + value.translation.width),
                        y: max(100, claim.boardPosition.y + value.translation.height)
                    ))
                    dragOffset = .zero
                }
        )
        .onTapGesture(perform: onSelect)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(claim.category.title): \(claim.content)")
    }
}

private struct ResearchClaimEditorSheet: View {
    var claim: ResearchClaim?
    var onSave: (String, ResearchClaimCategory) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var content: String
    @State private var category: ResearchClaimCategory

    init(claim: ResearchClaim?, onSave: @escaping (String, ResearchClaimCategory) -> Void) {
        self.claim = claim
        self.onSave = onSave
        _content = State(initialValue: claim?.content ?? "")
        _category = State(initialValue: claim?.category ?? .observation)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(claim == nil ? "New claim" : "Edit claim")
                .font(LociFont.title)
                .foregroundStyle(LociColor.ink)
            Picker("Category", selection: $category) {
                ForEach(ResearchClaimCategory.allCases) { category in
                    Text(category.title).tag(category)
                }
            }
            TextEditor(text: $content)
                .font(LociFont.body)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 140)
                .background(LociColor.surfaceRecessed, in: RoundedRectangle(cornerRadius: 9))
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save claim") {
                    onSave(content, category)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(LociColor.ink)
                .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 480)
        .background(LociColor.surface)
    }
}

private struct ResearchAnalysisCard: View {
    var analysis: ResearchAnalysis
    var sources: [ResearchSource]
    var onAccept: () -> Void
    var onReject: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Label("AI-GENERATED PROPOSAL", systemImage: "sparkles")
                    .font(LociFont.label.weight(.bold))
                    .foregroundStyle(.purple)
                Text(analysis.mode.title)
                    .font(LociFont.label)
                    .foregroundStyle(LociColor.inkTertiary)
                Spacer()
                Text(analysis.status.rawValue.capitalized)
                    .font(LociFont.label.weight(.semibold))
                    .foregroundStyle(analysis.status == .proposed ? .orange : LociColor.inkTertiary)
            }
            Text(analysis.content)
                .font(LociFont.caption)
                .foregroundStyle(LociColor.ink)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !sources.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("CONTEXT SOURCES")
                        .font(LociFont.label.weight(.bold))
                        .tracking(0.3)
                        .foregroundStyle(LociColor.inkTertiary)
                    ForEach(Array(sources.enumerated()), id: \.element.id) { index, source in
                        Text("[S\(index + 1)] \(source.title)")
                            .font(LociFont.label)
                            .foregroundStyle(LociColor.accent)
                    }
                }
            }
            HStack {
                Text("Local model: \(analysis.model) · \(analysis.createdAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(LociFont.label)
                    .foregroundStyle(LociColor.inkTertiary)
                Spacer()
                if analysis.status == .proposed {
                    Button("Reject", role: .destructive, action: onReject)
                        .controlSize(.small)
                    Button("Add as interpretation", action: onAccept)
                        .buttonStyle(.borderedProminent)
                        .tint(LociColor.ink)
                        .controlSize(.small)
                }
            }
        }
        .padding(14)
        .background(LociColor.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.purple.opacity(0.20), lineWidth: 1)
        }
    }
}

private struct WorkspaceNameSheet: View {
    let request: WorkspaceCreationRequest
    var onCreate: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String

    init(request: WorkspaceCreationRequest, onCreate: @escaping (String) -> Void) {
        self.request = request
        self.onCreate = onCreate
        _name = State(initialValue: request.template?.title ?? "New research workspace")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(request.template?.title ?? "New research workspace")
                .font(LociFont.title)
                .foregroundStyle(LociColor.ink)
            TextField("Workspace name", text: $name)
                .textFieldStyle(.roundedBorder)
            if let template = request.template {
                Text(template.brief)
                    .font(LociFont.caption)
                    .foregroundStyle(LociColor.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Claims, source records, and investigation events stay local in the selected library.")
                    .font(LociFont.caption)
                    .foregroundStyle(LociColor.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Create") {
                    onCreate(name)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 420)
        .background(LociColor.surface)
    }
}

private struct ResearchSourcePickerSheet: View {
    @Bindable var store: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var customTitle = ""
    @State private var customURI = ""
    @State private var customExcerpt = ""
    @State private var isAddingCustomSource = false
    @State private var selectedReferenceID: UUID?
    @State private var libraryExcerpt = ""

    private var matchingItems: [ReferenceItem] {
        let candidates = store.items.filter { !$0.isTrashed }
        guard !search.isEmpty else { return candidates }
        return candidates.filter {
            $0.title.localizedStandardContains(search)
                || $0.fileName.localizedStandardContains(search)
                || $0.subtitle.localizedStandardContains(search)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Add source")
                    .font(LociFont.title)
                    .foregroundStyle(LociColor.ink)
                Spacer()
                Button {
                    isAddingCustomSource.toggle()
                } label: {
                    Label(isAddingCustomSource ? "Choose from library" : "Add URL or path", systemImage: "link")
                }
                .buttonStyle(.borderless)
            }

            if isAddingCustomSource {
                TextField("Source title", text: $customTitle)
                    .textFieldStyle(.roundedBorder)
                TextField("URL or local path", text: $customURI)
                    .textFieldStyle(.roundedBorder)
                TextField("Excerpt or note (optional)", text: $customExcerpt, axis: .vertical)
                    .lineLimit(3...6)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Cancel") { dismiss() }
                    Button("Add source") {
                        store.addResearchSource(
                            title: customTitle,
                            sourceURI: customURI,
                            excerpt: customExcerpt
                        )
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(LociColor.ink)
                    .disabled(customTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || customURI.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            } else {
                TextField("Search library references", text: $search)
                    .textFieldStyle(.roundedBorder)
                List(matchingItems) { item in
                    Button {
                        selectedReferenceID = item.id
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(LociFont.caption.weight(.semibold))
                                .foregroundStyle(LociColor.ink)
                                .lineLimit(1)
                            Text(item.websiteURL?.absoluteString ?? item.fileName)
                                .font(LociFont.label)
                                .foregroundStyle(LociColor.inkTertiary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 2)
                        .background(selectedReferenceID == item.id ? LociColor.surfaceRecessed : .clear)
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
                if let selectedReference = matchingItems.first(where: { $0.id == selectedReferenceID }) {
                    Text("Add an optional excerpt or note to preserve the exact passage used as evidence.")
                        .font(LociFont.label)
                        .foregroundStyle(LociColor.inkTertiary)
                    TextField("Excerpt or note", text: $libraryExcerpt, axis: .vertical)
                        .lineLimit(2...4)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Spacer()
                        Button("Cancel") { dismiss() }
                        Button("Add selected source") {
                            store.addResearchSource(from: selectedReference, excerpt: libraryExcerpt)
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(LociColor.ink)
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 520, height: 480)
        .background(LociColor.surface)
    }
}

private struct InvestigationEventSheet: View {
    var sources: [ResearchSource]
    var onSave: (String, String, Date, UUID?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var detail = ""
    @State private var occurredAt = Date()
    @State private var sourceID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Investigation event")
                .font(LociFont.title)
                .foregroundStyle(LociColor.ink)
            TextField("Event title", text: $title)
                .textFieldStyle(.roundedBorder)
            TextField("Observation or decision (optional)", text: $detail, axis: .vertical)
                .lineLimit(3...6)
                .textFieldStyle(.roundedBorder)
            DatePicker("Occurred", selection: $occurredAt)
            if !sources.isEmpty {
                Picker("Related source", selection: $sourceID) {
                    Text("None").tag(UUID?.none)
                    ForEach(sources) { source in
                        Text(source.title).tag(Optional(source.id))
                    }
                }
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save event") {
                    onSave(title, detail, occurredAt, sourceID)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(LociColor.ink)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 460)
        .background(LociColor.surface)
    }
}
