# ADR 002 — Search and tag filter

- Status: **Accepted** by Vika on 2026-12-14.

## Context

History must let the user find entries: search with debounce and a tag filter (roadmap). The rules must be predictable and unit testable without waiting for real time.

## Decision

1. **What search matches.** The note, the mood name ("Good") and the tag names ("Work"). Matching uses `localizedStandardContains`, so it ignores case and diacritics. The query is split into words and **every word** must match one of those fields, so "great run" finds a Great entry with the note "Morning run". Leading and trailing spaces are ignored; an empty query shows everything.
2. **Debounce.** Typing goes through Combine's `debounce` (300 ms on the main queue), so the list is not rebuilt on every keystroke. The debounce is injected as a function, `(AnyPublisher<String, Never>) -> AnyPublisher<String, Never>`; tests pass `{ $0 }` and check the rules synchronously, and one test checks the real debounce.
3. **Tag filter.** Selected tags **narrow** the list: an entry must contain every selected tag. Adding a tag never shows more entries, like adding a search word. The filter lives in a menu in the navigation bar titled "Show entries with all selected tags", so the AND rule is visible (review on PR #5). Tag items keep the menu open (`.keepsMenuPresented`), so several tags can be picked at once; "Show All" clears them.
4. **Search and filter combine.** Both apply at the same time.
5. **Empty result.** If the journal has entries but none match, the screen says "No matching entries" instead of the empty-journal message. The text names what is filtering (the search word, the tags, or both), and a **Clear Filters** button resets the search and the tags at once (review on PR #5).

## Rejected

- **Any selected tag (OR).** Selecting more tags would show more entries, which is surprising next to a search field that narrows.
- **Searching only the note.** Many entries have no note; "work" should find work entries.
- **No debounce.** Each keystroke would regroup the whole journal.

## Consequences

- The rules are covered by `HistoryViewModelTests` without timing.
- The UI tests search for a note from the demo data and filter by a tag.
