//
//  TitleTokenTests.swift
//  TmuxAgentWatchTests
//

import Testing

@testable import TmuxAgentWatch

private let token = "tmux-agent-watch-3F2504E0-4F89-11D3-9A0C-0305E82C3301"

@Test func tokenMatchesUndecoratedTitle() {
    #expect(TitleToken.isCarried(by: token, token: token))
}

// Ghostty's default `bell-features = title` publishes "🔔 <title>" for a
// surface that rang the bell while unfocused.
@Test func tokenMatchesBellDecoratedTitle() {
    #expect(TitleToken.isCarried(by: "🔔 \(token)", token: token))
}

@Test func tokenDoesNotMatchOtherTitles() {
    #expect(!TitleToken.isCarried(by: "[host] work: vim", token: token))
    #expect(!TitleToken.isCarried(by: nil, token: token))
    #expect(!TitleToken.isCarried(by: "\(token) — extra", token: token))
}

@Test func restoreKeepsUndecoratedPreviousTitle() {
    #expect(
        TitleToken.titleToRestore(
            previous: "[host] work: vim", tokenTitle: token, token: token)
            == "[host] work: vim")
}

// The terminal re-adds its own decoration, so it must not be written back.
@Test func restoreStripsTerminalDecoration() {
    #expect(
        TitleToken.titleToRestore(
            previous: "🔔 [host] work: vim", tokenTitle: "🔔 \(token)", token: token)
            == "[host] work: vim")
}

// The bell rang after the previous title was read: nothing to strip.
@Test func restoreKeepsPreviousTitleLackingTheDecoration() {
    #expect(
        TitleToken.titleToRestore(
            previous: "[host] work: vim", tokenTitle: "🔔 \(token)", token: token)
            == "[host] work: vim")
}

@Test func restoreFallsBackToEmptyWithoutPreviousTitle() {
    #expect(TitleToken.titleToRestore(previous: nil, tokenTitle: token, token: token) == "")
}
