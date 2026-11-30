import Foundation
import SQLite3

/// What T3 Code knows about one of the agent sessions it launched.
nonisolated struct T3CodeThread: Equatable, Sendable {
    let threadID: String
    /// The thread's name in T3 Code's sidebar — `Improve agent detection`, not the scratch
    /// folder `2026-11-30-make-me-something-f47145be` the agent happens to run in.
    let title: String
    /// The thread that delegated this one, when another thread did. T3 Code can hand work to a
    /// Claude, Codex or Antigravity thread of its own, and each of those runs as a separate
    /// agent with its own hooks — this is the only thing that says they belong together.
    let parentThreadID: String?
    /// The project's name in T3 Code, or `nil` for a thread with no project (T3 Code runs those
    /// in a throwaway folder whose name means nothing).
    let projectTitle: String?
}

/// Reads T3 Code's own record of its threads, so its sessions get their real names and its
/// delegated agents land under the thread that started them.
///
/// T3 Code drives Claude Code, Codex and Antigravity as ordinary agents, so each of its threads
/// arrives through the hooks like any other session — named after its folder, and with nothing
/// in the payload linking a delegated helper to the thread that asked for it. T3 Code's state
/// database has both: every thread's title and lineage, and the agent's own session id for each
/// thread (`nativeThreadRef.nativeId`), which is the id our hooks key sessions on.
///
/// Read-only and best-effort. The database belongs to another app and its schema can change
/// under us; any failure is "not a T3 Code session", never an error the user sees.
actor T3CodeThreadDirectory {
    private let databasePath: String
    private var database: OpaquePointer?
    private var checkedExistenceAt = Date.distantPast
    private var databaseExists = false

    init(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        let base = environment["T3CODE_HOME"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
            ?? home.appendingPathComponent(".t3")
        databasePath = base.appendingPathComponent("userdata/statev2.sqlite").path
    }

    deinit {
        if let database { sqlite3_close_v2(database) }
    }

    /// The thread an agent session belongs to.
    ///
    /// `nativeSessionID` is the agent's own session id. `launchThreadID` is the
    /// `T3CODE_THREAD_ID` T3 Code put in the agent's environment, when the agent's process could
    /// be read: it answers before T3 Code has recorded the session id, but one Codex app server
    /// serves every Codex thread, so it is only trusted when the thread does not already belong
    /// to a different session.
    func thread(nativeSessionID: String, launchThreadID: String?) -> T3CodeThread? {
        guard let database = openDatabase() else { return nil }
        let threadID = threadID(forNativeID: nativeSessionID, in: database)
            ?? launchThreadID.flatMap { candidate in
                isUnclaimed(candidate, by: nativeSessionID, in: database) ? candidate : nil
            }
        guard let threadID else { return nil }
        return thread(id: threadID, in: database)
    }

    // MARK: - Queries

    private func threadID(forNativeID nativeID: String, in database: OpaquePointer) -> String? {
        // `instr` first so the JSON is only parsed for the row that can match.
        let sql = """
            SELECT thread_id FROM orchestration_v2_projection_provider_threads
            WHERE thread_id IS NOT NULL
              AND instr(payload_json, ?1) > 0
              AND json_extract(payload_json, '$.nativeThreadRef.nativeId') = ?1
            ORDER BY updated_at DESC LIMIT 1
            """
        return query(sql, bindings: [nativeID], in: database) { statement in
            Self.text(statement, 0)
        }.first ?? nil
    }

    /// Whether a thread has no session of its own yet, or has this one.
    private func isUnclaimed(_ threadID: String, by nativeID: String, in database: OpaquePointer) -> Bool {
        let sql = """
            SELECT json_extract(payload_json, '$.nativeThreadRef.nativeId')
            FROM orchestration_v2_projection_provider_threads WHERE thread_id = ?1
            """
        let claimed = query(sql, bindings: [threadID], in: database) { Self.text($0, 0) }
            .compactMap { $0 }
        return claimed.isEmpty || claimed.contains(nativeID)
    }

    private func thread(id: String, in database: OpaquePointer) -> T3CodeThread? {
        let sql = """
            SELECT t.thread_id, t.title,
                   json_extract(t.payload_json, '$.lineage.parentThreadId'),
                   p.title, p.workspace_root
            FROM orchestration_v2_projection_threads t
            LEFT JOIN projection_projects p ON p.project_id = t.project_id
            WHERE t.thread_id = ?1 AND t.deleted_at IS NULL
            LIMIT 1
            """
        return query(sql, bindings: [id], in: database) { statement -> T3CodeThread? in
            guard let threadID = Self.text(statement, 0),
                  let title = Self.text(statement, 1)?
                      .trimmingCharacters(in: .whitespacesAndNewlines),
                  !title.isEmpty else { return nil }
            let root = Self.text(statement, 4) ?? ""
            // Projectless threads all share T3 Code's scratch folder as their "project".
            let isScratch = root.hasSuffix("/.t3/scratch") || root.hasSuffix("/.t3/scratch/")
            return T3CodeThread(
                threadID: threadID,
                title: title,
                parentThreadID: Self.text(statement, 2).flatMap { $0.isEmpty ? nil : $0 },
                projectTitle: isScratch ? nil : Self.text(statement, 3).flatMap { $0.isEmpty ? nil : $0 }
            )
        }.first ?? nil
    }

    // MARK: - SQLite

    private func openDatabase() -> OpaquePointer? {
        if let database { return database }
        // Most people do not have T3 Code; do not stat its folder on every hook event.
        let now = Date()
        if now.timeIntervalSince(checkedExistenceAt) >= 60 {
            checkedExistenceAt = now
            databaseExists = FileManager.default.fileExists(atPath: databasePath)
        }
        guard databaseExists else { return nil }

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(databasePath, &handle, flags, nil) == SQLITE_OK, let handle else {
            if let handle { sqlite3_close_v2(handle) }
            return nil
        }
        // T3 Code is writing to this file; never stall a hook behind its lock for long.
        sqlite3_busy_timeout(handle, 100)
        database = handle
        return handle
    }

    private func closeDatabase() {
        if let database { sqlite3_close_v2(database) }
        database = nil
    }

    private func query<Row>(
        _ sql: String,
        bindings: [String],
        in database: OpaquePointer,
        row: (OpaquePointer) -> Row
    ) -> [Row] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            // A schema we do not recognise, or a file replaced underneath us. Reopen next time.
            closeDatabase()
            return []
        }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, value) in bindings.enumerated() {
            sqlite3_bind_text(statement, Int32(index + 1), value, -1, transient)
        }
        var rows: [Row] = []
        while true {
            let step = sqlite3_step(statement)
            guard step == SQLITE_ROW else {
                if step != SQLITE_DONE { closeDatabase() }
                break
            }
            rows.append(row(statement))
        }
        return rows
    }

    private static func text(_ statement: OpaquePointer, _ column: Int32) -> String? {
        guard let pointer = sqlite3_column_text(statement, column) else { return nil }
        return String(cString: pointer)
    }
}
