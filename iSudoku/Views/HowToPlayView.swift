import SwiftUI

private struct MiniGrid: View {
    var highlightConflict = false
    var showNotes = false

    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<3) { r in
                HStack(spacing: 2) {
                    ForEach(0..<3) { c in
                        cell(r, c)
                    }
                }
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 6).fill(Theme.bgPanel2))
    }

    @ViewBuilder
    private func cell(_ r: Int, _ c: Int) -> some View {
        let isConflictCell = highlightConflict && ((r == 0 && c == 0) || (r == 0 && c == 2))
        RoundedRectangle(cornerRadius: 3)
            .fill(isConflictCell ? Theme.conflictBg : Theme.bgPanel)
            .frame(width: 20, height: 20)
            .overlay(
                Group {
                    if showNotes && r == 1 && c == 1 {
                        Text("1 2\n4 5").font(.system(size: 5)).foregroundColor(Theme.noteText)
                    } else if r == 1 && c == 1 {
                        Text("7")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Theme.userDigit)
                    } else if isConflictCell {
                        Text("7").font(.system(size: 11, weight: .bold)).foregroundColor(Theme.conflictText)
                    }
                }
            )
    }
}

struct HowToPlayView: View {
    @EnvironmentObject var loc: Localization
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    CircleIconButton(systemName: "chevron.left", label: loc.t("backToMenu"), action: onClose)
                    Spacer()
                    Text(loc.t("htpTitle")).font(.scaled(17, .semibold)).foregroundColor(Theme.text)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding()

                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        Text(loc.t("htpIntro"))
                            .font(.scaled(15))
                            .foregroundColor(Theme.textDim)

                        VStack(alignment: .leading, spacing: 10) {
                            Text(loc.t("htpRuleTitle")).font(.scaled(16, .bold)).foregroundColor(Theme.accent)
                            Text(loc.t("htpRuleBody")).font(.scaled(14)).foregroundColor(Theme.textDim)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(loc.t("htpGivenTitle")).font(.scaled(16, .bold)).foregroundColor(Theme.accent)
                            Text(loc.t("htpGivenBody")).font(.scaled(14)).foregroundColor(Theme.textDim)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(loc.t("htpConflictTitle")).font(.scaled(16, .bold)).foregroundColor(Theme.accent)
                            HStack(alignment: .top, spacing: 16) {
                                Text(loc.t("htpConflictBody")).font(.scaled(14)).foregroundColor(Theme.textDim)
                                MiniGrid(highlightConflict: true)
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(loc.t("htpNotesTitle")).font(.scaled(16, .bold)).foregroundColor(Theme.accent)
                            HStack(alignment: .top, spacing: 16) {
                                Text(loc.t("htpNotesBody")).font(.scaled(14)).foregroundColor(Theme.textDim)
                                MiniGrid(showNotes: true)
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(loc.t("htpChallengeTitle")).font(.scaled(16, .bold)).foregroundColor(Theme.accent)
                            Text(loc.t("htpChallengeBody")).font(.scaled(14)).foregroundColor(Theme.textDim)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text(loc.t("htpToolsTitle")).font(.scaled(16, .bold)).foregroundColor(Theme.accent)
                            toolRow(loc.t("hint"), loc.t("htpHintTool"))
                            toolRow(loc.t("undo"), loc.t("htpUndoTool"))
                        }
                    }
                    .padding(20)
                }

                Button(loc.t("htpCloseButton"), action: onClose)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.bottom, 20)
            }
        }
    }

    private func toolRow(_ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(title).font(.scaled(14, .bold)).foregroundColor(Theme.text)
            Text(": " + body).font(.scaled(14)).foregroundColor(Theme.textDim)
        }
    }
}
