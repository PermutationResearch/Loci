import Foundation
import GRDB
import Testing
@testable import Loci

@Suite("Research workspaces")
struct ResearchWorkspaceTests {
    @Test("Creative board templates cover the five requested themes")
    func creativeTemplatesCoverRequestedThemes() {
        #expect(CreativeBoardTemplate.allCases.map(\.title) == [
            "Fashion & Vintage Luxury",
            "Hair, Wigs & Makeup",
            "Gothic-Glam",
            "Victorian Interiors",
            "Photography & Image Editing"
        ])
        #expect(ResearchAnalysisMode.allCases.count == 7)
        #expect(ResearchClaimCategory.allCases.count == 5)
        #expect(ClaimSourceRelation.allCases.map(\.title) == ["Supports", "Contradicts", "Context"])
    }

    @Test("Repeated analysis preserves whether claims were AI-generated")
    func claimPromptEntryPreservesAuthorship() {
        let now = Date()
        let userClaim = ResearchClaim(
            id: UUID(), workspaceID: UUID(), category: .interpretation, content: "Same text",
            reviewStatus: .accepted, isAIGenerated: false, analysisID: nil, boardPosition: .zero,
            createdAt: now, updatedAt: now
        )
        let generatedClaim = ResearchClaim(
            id: UUID(), workspaceID: userClaim.workspaceID, category: .interpretation, content: "Same text",
            reviewStatus: .accepted, isAIGenerated: true, analysisID: UUID(), boardPosition: .zero,
            createdAt: now, updatedAt: now
        )

        #expect(LLMWikiCompiler.researchClaimPromptEntry(userClaim) == "[Interpretation; user-authored] Same text")
        #expect(LLMWikiCompiler.researchClaimPromptEntry(generatedClaim) == "[Interpretation; AI-generated] Same text")
    }

    @Test("Quick Note provenance resolves to its stored raw source")
    @MainActor
    func quickNoteSourceURIUsesExistingRawFile() throws {
        let root = try makeTemporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let note = ReferenceItem(
            id: UUID(),
            title: "Field note",
            subtitle: "Quick Note",
            fileName: "field-note.md",
            kind: .typography,
            group: .memory,
            theme: .paper,
            aspectRatio: 0.82,
            collectionID: nil,
            isInbox: true,
            isTrashed: false,
            thumbnailPath: nil,
            canvasPosition: .zero,
            infinityPosition: .zero
        )
        MarkdownVault.writeRawSourcePackage(
            for: note,
            source: .clipboard,
            payload: "Original Quick Note content.",
            rootURL: root
        )
        let expectedURL = root
            .appendingPathComponent("raw/\(MarkdownVault.slug(for: note))", isDirectory: true)
            .appendingPathComponent("extracted.txt")
        let resolvedURI = LibraryStore.researchSourceURI(
            for: note,
            originalsURL: root.appendingPathComponent("Assets/Originals", isDirectory: true),
            vaultRootURL: root
        )

        #expect(resolvedURI == expectedURL.path)
        #expect(FileManager.default.fileExists(atPath: resolvedURI ?? ""))
    }

    @Test("Version five migration preserves existing references and original files")
    @MainActor
    func migrationPreservesExistingLibraryAndOriginals() throws {
        let root = try makeTemporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try createVersionFourLibrary(at: root)

        let originalURL = root
            .appendingPathComponent("Assets/Originals", isDirectory: true)
            .appendingPathComponent("field-notes.md")
        try FileManager.default.createDirectory(
            at: originalURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let originalContents = "# Original field notes\nUnmodified source."
        try Data(originalContents.utf8).write(to: originalURL)

        let store = try LociPersistentStore(rootURL: root)
        let snapshot = store.loadSnapshot()
        let migrated = try store.grdbQueue!.read { db in
            try Int.fetchOne(db, sql: "SELECT MAX(version) FROM schema_migrations")
        }
        let workspaceCount = try store.grdbQueue!.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM research_workspaces")
        }

        #expect(migrated == 5)
        #expect(snapshot.collections.map(\.name) == ["Field research"])
        #expect(snapshot.references.map(\.title) == ["Original field notes"])
        #expect(try String(contentsOf: originalURL, encoding: .utf8) == originalContents)
        #expect(workspaceCount == 0)
    }

    @Test("Research records round-trip and require explicit acceptance of AI analysis")
    @MainActor
    func recordsRoundTripAndAcceptAnalysisExplicitly() throws {
        let root = try makeTemporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try LociPersistentStore(rootURL: root)
        let now = Date()
        let workspace = ResearchWorkspace(
            id: UUID(),
            name: "Archive provenance",
            kind: .research,
            template: nil,
            createdAt: now,
            updatedAt: now
        )
        let source = ResearchSource(
            id: UUID(),
            workspaceID: workspace.id,
            title: "Catalog record",
            sourceURI: "https://example.test/catalog/17",
            excerpt: "The catalog dates this object to 1890.",
            referenceID: nil,
            boardPosition: CGPoint(x: 120, y: 180),
            createdAt: now
        )
        let claim = ResearchClaim(
            id: UUID(),
            workspaceID: workspace.id,
            category: .observation,
            content: "The catalog gives the date as 1890.",
            reviewStatus: .accepted,
            isAIGenerated: false,
            analysisID: nil,
            boardPosition: CGPoint(x: 640, y: 180),
            createdAt: now,
            updatedAt: now
        )
        let analysis = ResearchAnalysis(
            id: UUID(),
            workspaceID: workspace.id,
            mode: .evidenceEvaluation,
            model: "test-local-model",
            content: "The catalog supports the date, but corroboration is still needed. [S1]",
            sourceIDs: [source.id],
            status: .proposed,
            createdAt: now,
            acceptedAt: nil
        )

        try store.saveResearchWorkspace(workspace)
        try store.saveResearchSource(source)
        try store.saveResearchClaim(claim)
        try store.saveResearchClaimSourceLink(
            ResearchClaimSourceLink(
                claimID: claim.id,
                sourceID: source.id,
                relation: .supports,
                note: ""
            )
        )
        try store.saveInvestigationEvent(
            InvestigationEvent(
                id: UUID(),
                workspaceID: workspace.id,
                occurredAt: now,
                title: "Catalog checked",
                detail: "Transcribed the catalog date.",
                sourceID: source.id,
                createdAt: now
            )
        )
        try store.saveInvestigationEvent(
            InvestigationEvent(
                id: UUID(),
                workspaceID: workspace.id,
                occurredAt: now.addingTimeInterval(60),
                title: "Follow-up comparison",
                detail: "Compared a second catalog.",
                sourceID: nil,
                createdAt: now
            )
        )
        try store.saveResearchAnalysis(analysis)

        let proposedResult = try store.loadResearchWorkspaceSnapshot(id: workspace.id)
        let proposedSnapshot = try #require(proposedResult)
        #expect(proposedSnapshot.analyses.first?.status == .proposed)
        #expect(proposedSnapshot.claims.count == 1)
        #expect(proposedSnapshot.links.first?.relation == .supports)
        #expect(proposedSnapshot.events.map(\.title) == ["Follow-up comparison", "Catalog checked"])
        #expect(proposedSnapshot.events.last?.sourceID == source.id)
        #expect(proposedSnapshot.sources.first?.sourceURI == source.sourceURI)
        #expect(proposedSnapshot.sources.first?.boardPosition == source.boardPosition)
        #expect(proposedSnapshot.claims.first?.boardPosition == claim.boardPosition)

        let generatedClaim = ResearchClaim(
            id: UUID(),
            workspaceID: workspace.id,
            category: .interpretation,
            content: analysis.content,
            reviewStatus: .accepted,
            isAIGenerated: true,
            analysisID: analysis.id,
            boardPosition: CGPoint(x: 640, y: 380),
            createdAt: now,
            updatedAt: now
        )
        try store.acceptResearchAnalysis(id: analysis.id, claim: generatedClaim)

        let acceptedResult = try store.loadResearchWorkspaceSnapshot(id: workspace.id)
        let acceptedSnapshot = try #require(acceptedResult)
        #expect(acceptedSnapshot.analyses.first?.status == .accepted)
        #expect(acceptedSnapshot.claims.contains {
            $0.id == generatedClaim.id && $0.isAIGenerated && $0.analysisID == analysis.id
        })
        #expect(acceptedSnapshot.links.contains {
            $0.claimID == generatedClaim.id && $0.sourceID == source.id && $0.relation == .contextual
        })
    }

    @Test("Claim and source records cannot be linked across workspaces")
    @MainActor
    func rejectsCrossWorkspaceEvidenceLink() throws {
        let root = try makeTemporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try LociPersistentStore(rootURL: root)
        let now = Date()
        let first = ResearchWorkspace(id: UUID(), name: "One", kind: .research, template: nil, createdAt: now, updatedAt: now)
        let second = ResearchWorkspace(id: UUID(), name: "Two", kind: .research, template: nil, createdAt: now, updatedAt: now)
        let claim = ResearchClaim(
            id: UUID(), workspaceID: first.id, category: .fact, content: "A", reviewStatus: .accepted,
            isAIGenerated: false, analysisID: nil, boardPosition: .zero, createdAt: now, updatedAt: now
        )
        let source = ResearchSource(
            id: UUID(), workspaceID: second.id, title: "B", sourceURI: "https://example.test",
            excerpt: "", referenceID: nil, boardPosition: .zero, createdAt: now
        )

        try store.saveResearchWorkspace(first)
        try store.saveResearchWorkspace(second)
        try store.saveResearchClaim(claim)
        try store.saveResearchSource(source)
        #expect(throws: (any Error).self) {
            try store.saveResearchClaimSourceLink(
                ResearchClaimSourceLink(claimID: claim.id, sourceID: source.id, relation: .supports, note: "")
            )
        }
    }

    @Test("Research workspace snapshot reads 500 linked claims and sources efficiently")
    @MainActor
    func snapshotPerformanceWithFiveHundredLinkedRecords() throws {
        let root = try makeTemporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try LociPersistentStore(rootURL: root)
        let now = ISO8601DateFormatter().string(from: Date())
        let workspace = ResearchWorkspace(
            id: UUID(), name: "Performance fixture", kind: .research, template: nil,
            createdAt: Date(), updatedAt: Date()
        )
        try store.saveResearchWorkspace(workspace)
        let sourceIDs = (0..<500).map { _ in UUID() }
        let claimIDs = (0..<500).map { _ in UUID() }

        try store.grdbQueue!.write { db in
            for index in 0..<500 {
                try db.execute(
                    sql: """
                    INSERT INTO research_sources (id, workspace_id, title, source_uri, excerpt, board_x, board_y, created_at)
                    VALUES (?, ?, ?, ?, ?, 220, ?, ?)
                    """,
                    arguments: [
                        sourceIDs[index].uuidString,
                        workspace.id.uuidString,
                        "Source \(index)",
                        "https://example.test/source/\(index)",
                        "A source excerpt for record \(index).",
                        Double(index * 20),
                        now
                    ]
                )
                try db.execute(
                    sql: """
                    INSERT INTO research_claims (
                        id, workspace_id, category, content, review_status, is_ai_generated,
                        board_x, board_y, created_at, updated_at
                    )
                    VALUES (?, ?, 'observation', ?, 'accepted', 0, 680, ?, ?, ?)
                    """,
                    arguments: [
                        claimIDs[index].uuidString,
                        workspace.id.uuidString,
                        "Observed detail \(index)",
                        Double(index * 20),
                        now,
                        now
                    ]
                )
                try db.execute(
                    sql: """
                    INSERT INTO research_claim_sources (claim_id, source_id, relation, note, created_at)
                    VALUES (?, ?, 'supports', '', ?)
                    """,
                    arguments: [claimIDs[index].uuidString, sourceIDs[index].uuidString, now]
                )
            }
        }

        let start = DispatchTime.now().uptimeNanoseconds
        let snapshotResult = try store.loadResearchWorkspaceSnapshot(id: workspace.id)
        let snapshot = try #require(snapshotResult)
        let elapsedMilliseconds = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
        print("Loaded 500 claims, 500 sources and 500 evidence links in \(Int(elapsedMilliseconds)) ms on this Mac.")
        #expect(snapshot.claims.count == 500)
        #expect(snapshot.sources.count == 500)
        #expect(snapshot.links.count == 500)
        #expect(elapsedMilliseconds < 1_500)
    }

    private func makeTemporaryRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("LociResearchTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private func createVersionFourLibrary(at root: URL) throws {
        let databaseURL = root.appendingPathComponent(AppBrand.databaseFileName)
        let collectionID = UUID().uuidString
        let referenceID = UUID().uuidString
        let queue = try DatabaseQueue(path: databaseURL.path)
        try queue.write { db in
            try db.execute(sql: "CREATE TABLE schema_migrations (version INTEGER PRIMARY KEY, applied_at TEXT NOT NULL)")
            for version in 1...4 {
                try db.execute(
                    sql: "INSERT INTO schema_migrations (version, applied_at) VALUES (?, ?)",
                    arguments: [version, "2024-01-01T00:00:00Z"]
                )
            }
            try db.execute(
                sql: """
                CREATE TABLE collections (
                    id TEXT PRIMARY KEY, name TEXT NOT NULL, symbol TEXT NOT NULL, tint_hex TEXT NOT NULL,
                    created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT,
                    brief TEXT NOT NULL DEFAULT ''
                )
                """
            )
            try db.execute(
                sql: """
                CREATE TABLE reference_items (
                    id TEXT PRIMARY KEY, title TEXT NOT NULL, subtitle TEXT NOT NULL, file_name TEXT NOT NULL,
                    kind TEXT NOT NULL, group_name TEXT NOT NULL, theme TEXT NOT NULL, aspect_ratio REAL NOT NULL,
                    collection_id TEXT REFERENCES collections(id) ON DELETE SET NULL,
                    is_inbox INTEGER NOT NULL DEFAULT 0, is_trashed INTEGER NOT NULL DEFAULT 0,
                    canvas_x REAL NOT NULL DEFAULT 0, canvas_y REAL NOT NULL DEFAULT 0,
                    infinity_x REAL NOT NULL DEFAULT 0, infinity_y REAL NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT
                )
                """
            )
            try db.execute(
                sql: """
                CREATE TABLE assets (
                    id TEXT PRIMARY KEY, reference_id TEXT REFERENCES reference_items(id) ON DELETE CASCADE,
                    role TEXT NOT NULL, original_path TEXT, thumbnail_path TEXT, mime_type TEXT,
                    byte_count INTEGER NOT NULL DEFAULT 0, width REAL, height REAL, checksum TEXT,
                    created_at TEXT NOT NULL
                )
                """
            )
            try db.execute(
                sql: """
                CREATE TABLE import_jobs (
                    id TEXT PRIMARY KEY, source TEXT NOT NULL, status TEXT NOT NULL, payload TEXT NOT NULL,
                    reference_id TEXT, error_message TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL
                )
                """
            )
            try db.execute(
                sql: """
                CREATE TABLE document_views (
                    id TEXT PRIMARY KEY, reference_id TEXT NOT NULL, opened_at TEXT NOT NULL, closed_at TEXT,
                    duration_seconds REAL NOT NULL DEFAULT 0, page_count INTEGER NOT NULL DEFAULT 0
                )
                """
            )
            try db.execute(
                sql: """
                CREATE TABLE page_views (
                    id TEXT PRIMARY KEY, reference_id TEXT NOT NULL, view_id TEXT NOT NULL,
                    page_index INTEGER NOT NULL, viewed_at TEXT NOT NULL, duration_seconds REAL NOT NULL DEFAULT 0
                )
                """
            )
            try db.execute(
                sql: """
                CREATE TABLE share_tokens (
                    id TEXT PRIMARY KEY, reference_id TEXT NOT NULL, token TEXT NOT NULL UNIQUE,
                    created_at TEXT NOT NULL, expires_at TEXT, access_count INTEGER NOT NULL DEFAULT 0
                )
                """
            )
            try db.execute(
                sql: """
                INSERT INTO collections (id, name, symbol, tint_hex, created_at, updated_at, brief)
                VALUES (?, 'Field research', 'books.vertical', 'system-blue', ?, ?, 'Source-led')
                """,
                arguments: [collectionID, "2024-01-01T00:00:00Z", "2024-01-01T00:00:00Z"]
            )
            try db.execute(
                sql: """
                INSERT INTO reference_items (
                    id, title, subtitle, file_name, kind, group_name, theme, aspect_ratio, collection_id,
                    created_at, updated_at
                )
                VALUES (?, 'Original field notes', 'Quick Note', 'field-notes.md', 'typography', 'Memory', 'paper', 1, ?, ?, ?)
                """,
                arguments: [referenceID, collectionID, "2024-01-01T00:00:00Z", "2024-01-01T00:00:00Z"]
            )
        }
    }
}
