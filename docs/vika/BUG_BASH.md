# Bug bash on a real iPhone (item #15)

Vika · to be run on a physical iPhone after History is merged into `dev`.

## Setup

1. In Xcode, choose the **MoodJournal** scheme and your iPhone as the destination. Sign with your personal team (**Signing & Capabilities**) if Xcode asks.
2. First run: **Run ▸ Arguments**, turn on `-resetData`, run once, then turn it off again, so the journal starts empty.
3. Second run: turn on `-seedDemoData` for a full journal, then turn it off again.
4. Note the iPhone model and the iOS version below.

Device: _model_ · iOS _version_ · Commit: _short hash of `dev`_

## Checklist

Tick each line and write any problem in the table below.

**Log**
- [ ] Log a mood with a tag and a note; the ball drops into the jar, the latest card updates.
- [ ] Tilt the phone: the balls roll. With **Settings ▸ Accessibility ▸ Motion ▸ Reduce Motion** on, they don't.
- [ ] Cancel the form with changes: "Discard Changes" is asked.
- [ ] Allow location: the new entry gets weather. Deny it: saving still works.

**History**
- [ ] The entry from Log is at the top of "This week".
- [ ] Tap it, change the mood, save: the row updates in place; Log and Insights update too.
- [ ] Swipe to delete: the row goes away; it stays deleted after killing and reopening the app.
- [ ] Search for a word from a note; type something that doesn't exist: "No matching entries".
- [ ] Filter by a tag, then by two tags; "Show All" clears it.
- [ ] Search while the keyboard is up, then tap a row: the edit form opens.

**Insights and Mood & Weather**
- [ ] The averages, streak, chart and tag podium change after logging or deleting.
- [ ] Mood & Weather opens and goes back.

**Whole app**
- [ ] Dark Mode (Control Centre) on every tab.
- [ ] Largest text size (**Settings ▸ Accessibility ▸ Display & Text Size ▸ Larger Text**) on every tab: nothing clipped, everything reachable by scrolling.
- [ ] VoiceOver: every tab, row and button reads a sensible label; swipe up/down on a History row offers "Delete".
- [ ] Background the app for a minute and return; rotate if the app allows it.
- [ ] Leave the app open over midnight (or change the time): "Today" and "This week" refresh.

## Findings

| # | Screen | Steps | Expected | Actual | Owner | Issue |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | | | | | | |

Open a GitHub issue for each real bug and tell its owner in the team chat.
