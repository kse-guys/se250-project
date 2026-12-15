import Foundation

/// How the entry form was opened: a new entry (optionally with a mood tapped on Today)
/// or an existing entry from History.
enum EntryFormMode: Equatable {
    case new(MoodLevel?)
    case edit(MoodEntry)
}
