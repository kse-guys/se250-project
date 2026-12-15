# ADR 002 — Replace demo entries in one write

Implemented on `lena/settings-and-app-wiring` · 2026-12-14

The Settings demo action replaces the user's journal after confirmation. A sequence of delete and add operations could expose an empty or partial journal if a write failed along the way.

Use `MoodRepository.replaceAll(with:)` with the existing serial queue and atomic file writer. Publish the sorted replacement once, after saving it. A failed replacement leaves the original journal in memory and on disk. The existing seeder supplies the demo entries. [File repository](../../../MoodJournal/Services/FileMoodRepository.swift) · [Repository tests](../../../MoodJournalTests/FileMoodRepositoryTests.swift)
