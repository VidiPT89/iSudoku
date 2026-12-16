import Foundation
import Combine

enum Lang: String {
    case pt, en
}

/// Tiny map-backed localizer. Follows the device language (Portuguese, else English) until the
/// player picks one in Settings. Published so SwiftUI recomposes when the language changes.
final class Localization: ObservableObject {
    static let shared = Localization()

    private static let key = "isudoku-lang"

    @Published private(set) var lang: Lang

    /// The language picked in Settings, or nil to follow the device.
    var choice: Lang? {
        get { UserDefaults.standard.string(forKey: Self.key).flatMap(Lang.init) }
        set {
            UserDefaults.standard.set(newValue?.rawValue, forKey: Self.key)
            lang = newValue ?? Self.deviceLanguage()
        }
    }

    private init() {
        lang = UserDefaults.standard.string(forKey: Self.key).flatMap(Lang.init) ?? Self.deviceLanguage()
    }

    static func deviceLanguage(_ preferred: [String] = Locale.preferredLanguages) -> Lang {
        preferred.first?.lowercased().hasPrefix("pt") == true ? .pt : .en
    }

    /// For dates, and so VoiceOver reads the texts with the right voice.
    var locale: Locale { Locale(identifier: lang == .pt ? "pt-PT" : "en") }

    /// A day number of DailyPuzzle, written out.
    func day(_ number: Int, _ style: Date.FormatStyle) -> String {
        var style = style
        style.timeZone = TimeZone(identifier: "UTC")!
        style.locale = locale
        return Date(timeIntervalSince1970: Double(number) * 86_400).formatted(style)
    }

    func dayAndMonth(_ number: Int) -> String { day(number, Date.FormatStyle().day().month(.wide)) }

    func t(_ key: String) -> String {
        strings[lang]?[key] ?? academyStrings[lang]?[key] ?? key
    }

    func fill(_ key: String, _ values: [String: String]) -> String {
        values.reduce(t(key)) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }

    /// One sentence explaining an elimination, shared by hints and Academy drills.
    func eliminationText(_ e: Elimination) -> String {
        func line(_ unit: SudokuUnit) -> String { fill(unit.kind == .row ? "lineRow" : "lineCol", ["n": "\(unit.index + 1)"]) }
        func cellRef(_ i: Int) -> String { fill("cellRef", ["r": "\(i / 9 + 1)", "c": "\(i % 9 + 1)"]) }
        func list(_ items: [String]) -> String {
            items.count < 2 ? items.joined() : items.dropLast().joined(separator: ", ") + t("and") + items.last!
        }
        switch e.kind {
        case .pointing: return fill("elimPointing", ["b": "\(e.source.index + 1)", "d": "\(e.digits[0])", "line": line(e.target)])
        case .claiming: return fill("elimClaiming", ["b": "\(e.target.index + 1)", "d": "\(e.digits[0])", "line": line(e.source)])
        case .xWing:
            return fill(e.source.kind == .row ? "elimXWingRows" : "elimXWingCols",
                        ["a": "\(e.base[0] + 1)", "b": "\(e.base[1] + 1)", "d": "\(e.digits[0])", "x": "\(e.cover[0] + 1)", "y": "\(e.cover[1] + 1)"])
        case .swordfish:
            return fill(e.source.kind == .row ? "elimSwordfishRows" : "elimSwordfishCols",
                        ["lines": list(e.base.map { "\($0 + 1)" }), "d": "\(e.digits[0])", "cover": list(e.cover.map { "\($0 + 1)" })])
        case .xyWing:
            return fill("elimXYWing", ["p": cellRef(e.cells[0]), "q": cellRef(e.cells[1]), "r": cellRef(e.cells[2]),
                                       "x": "\(e.digits[0])", "y": "\(e.digits[1])", "z": "\(e.digits[2])"])
        case .pair, .hiddenPair, .triple:
            let key = e.kind == .pair ? "elimPair" : e.kind == .triple ? "elimTriple" : "elimHiddenPair"
            let ofKey = e.source.kind == .row ? "ofRow" : e.source.kind == .col ? "ofCol" : "ofBox"
            return fill(key, ["cells": list(e.cells.map(cellRef)), "digits": list(e.digits.map(String.init)),
                              "of": fill(ofKey, ["n": "\(e.source.index + 1)"])])
        }
    }

    /// Hint panel text: the elimination steps, then either the clue (where to look) or, once
    /// revealed, the deduction that fills the cell. One sentence per line.
    func hintExplanation(_ hint: HintPlan) -> String {
        var lines = hint.eliminations.map(eliminationText)
        let prefix = hint.revealed ? "hint" : "clue"
        let key: String
        switch hint.technique {
        case .hidden: key = prefix + (hint.unit?.kind == .box ? "HiddenBox" : hint.unit?.kind == .row ? "HiddenRow" : "HiddenCol")
        case .naked: key = prefix + (hint.revealed && !hint.eliminations.isEmpty ? "NakedLeft" : "Naked")
        case .wrong: key = prefix + "Wrong"
        case .reveal: key = prefix + "Reveal"
        }
        lines.append(fill(key, ["r": "\(hint.index / 9 + 1)", "c": "\(hint.index % 9 + 1)", "d": "\(hint.digit)"]))
        if !hint.revealed { lines.append(t("clueNext")) }
        return lines.joined(separator: "\n")
    }

    let strings: [Lang: [String: String]] = [
        .pt: [
            "mistakes": "Erros",
            "htpChallengeBody": "Cada número diferente da solução conta como um erro, mesmo sem conflito visível. Soma erros e dicas: 0 dá 3 estrelas, 1 a 3 dá 2 estrelas, 4 ou mais dá 1 estrela. O tempo não afeta as estrelas. Fica guardado o teu melhor resultado de cada nível.",
            "htpChallengeTitle": "Desafios e estrelas",
            "row": "Linha", "column": "Coluna", "emptyCell": "vazia", "fixedCell": "fixa", "conflictCell": "em conflito",
            "tapToContinue": "Toca para continuar",
            "developedBy": "Desenvolvido por",
            "privacy": "Política de Privacidade",

            "menuTag": "APRENDE A RESOLVER",
            "menuSubtitle": "Joga Sudoku e aprende as técnicas dos especialistas, com dicas que explicam cada passo.",
            "play": "Jogar",
            "continueGame": "Continuar",
            "howToPlay": "Como Jogar",

            "difficultyLabel": "Dificuldade",
            "easy": "Fácil",
            "medium": "Médio",
            "hard": "Difícil",
            "expert": "Expert",

            "challenges": "Desafios",
            "challengesTitle": "Desafios",
            "challengesSubtitle": "Puzzles com menos pistas até ao nível expert. Repete níveis para melhorar as tuas estrelas.",
            "level": "Nível",
            "locked": "Bloqueado",
            "levelReached": "Nível",
            "starsLabel": "Estrelas",
            "showEarlier": "Ver níveis anteriores",
            "nextLevel": "Próximo Nível",
            "backToLevels": "Voltar aos Níveis",
            "levelUnlocked": "Novo nível desbloqueado!",
            "levelCompleteSuffix": "Completo!",

            "notes": "Notas",
            "erase": "Apagar",
            "newGame": "Novo Jogo",
            "hint": "Dica",
            "undo": "Anular",
            "time": "Tempo",
            "moves": "Jogadas",
            "hintsLeft": "Dicas",
            "noHintsLeft": "Sem mais dicas disponíveis.",
            "sound": "Som",
            "reveal": "Revelar",
            "lineRow": "linha {n}", "lineCol": "coluna {n}",
            "ofRow": "da linha {n}", "ofCol": "da coluna {n}", "ofBox": "do bloco {n}",
            "cellRef": "(linha {r}, coluna {c})", "and": " e ",
            "elimPointing": "No bloco {b}, o {d} só pode ficar na {line}, por isso sai do resto da {line}.",
            "elimClaiming": "Na {line}, o {d} só pode ficar no bloco {b}, por isso sai das outras casas desse bloco.",
            "elimPair": "As casas {cells} só aceitam {digits}, por isso esses números saem das outras casas {of}.",
            "elimTriple": "Trio nu: as casas {cells} só aceitam {digits}, por isso esses números saem das outras casas {of}.",
            "elimHiddenPair": "Par escondido: {digits} só cabem nas casas {cells} {of}, por isso os outros candidatos saem dessas duas casas.",
            "elimXYWing": "XY-Wing: a casa {p} só pode ser {x} ou {y}. Se for {x}, a casa {q} é {z}; se for {y}, a casa {r} é {z}. Uma das duas é sempre {z}, por isso o {z} sai das casas que veem ambas.",
            "elimSwordfishRows": "Swordfish: nas linhas {lines}, o {d} só pode ficar nas colunas {cover}, por isso sai das outras casas dessas colunas.",
            "elimSwordfishCols": "Swordfish: nas colunas {lines}, o {d} só pode ficar nas linhas {cover}, por isso sai das outras casas dessas linhas.",
            "elimXWingRows": "X-Wing: nas linhas {a} e {b}, o {d} só pode ficar nas colunas {x} e {y}, por isso sai das outras casas dessas colunas.",
            "elimXWingCols": "X-Wing: nas colunas {a} e {b}, o {d} só pode ficar nas linhas {x} e {y}, por isso sai das outras casas dessas linhas.",
            "clueWrong": "Há um número errado na linha {r}.",
            "clueHiddenBox": "Olha para o bloco destacado: o {d} só tem uma casa possível.",
            "clueHiddenRow": "Olha para a linha {r}: o {d} só tem uma casa possível.",
            "clueHiddenCol": "Olha para a coluna {c}: o {d} só tem uma casa possível.",
            "clueNaked": "Na linha {r} há uma casa onde só cabe um número.",
            "clueReveal": "Não há dedução simples neste momento.",
            "clueNext": "Carrega em Revelar para preencher a casa (gasta uma dica).",
            "on": "ligado",
            "off": "desligado",
            "hintHiddenBox": "No bloco destacado, o {d} só cabe na linha {r}, coluna {c}.",
            "hintHiddenRow": "Na linha {r}, o {d} só cabe na coluna {c}.",
            "hintHiddenCol": "Na coluna {c}, o {d} só cabe na linha {r}.",
            "hintNaked": "Linha {r}, coluna {c}: só o {d} é possível. Os outros números já estão na mesma linha, coluna ou bloco.",
            "hintNakedLeft": "Linha {r}, coluna {c}: só sobra o {d}. Os outros candidatos dessa casa já foram eliminados.",
            "hintWrong": "Linha {r}, coluna {c} estava errada: a resposta é {d}.",
            "hintReveal": "Linha {r}, coluna {c}: não há dedução simples aqui de momento. A resposta é {d}.",

            "winTitle": "Grelha Completa!",
            "winSubtitle": "Resolveste o puzzle com sucesso.",
            "playAgain": "Jogar Novamente",
            "techniquesUsed": "Técnicas deste puzzle",
            "practiseNext": "Treinar: {name}",
            "autoNotes": "Preencher",
            "autoNotesLabel": "Preencher todas as notas",
            "notesFilled": "Notas preenchidas. Anular repõe as anteriores.",

            "daily": "Puzzle Diário",
            "dailySubtitle": "Um puzzle novo por dia, igual para toda a gente. Fácil à segunda, Expert ao fim de semana.",
            "dailyPlay": "Jogar o puzzle de hoje",
            "dailyContinue": "Continuar o puzzle de hoje",
            "dailyDone": "Puzzle de hoje resolvido. Volta amanhã!",
            "dailyDoneShort": "feito",
            "dailyNotDone": "por fazer",
            "streak": "Dias seguidos",
            "bestStreak": "Melhor sequência",
            "confirmRestartDailyTitle": "Recomeçar o Puzzle?",
            "back": "Voltar",
            "shareResult": "Partilhar resultado",
            "dailyShareText": "iSudoku, puzzle de {date}\n⏱ {time} · 💡 Dicas: {hints} · 🔥 Dias seguidos: {streak}\nhttps://apps.apple.com/app/id6827277279",
            "dailyPending": "Ficou por acabar o puzzle de {date}. Podes terminá-lo e ainda conta para esse dia.",
            "dailyPendingContinue": "Continuar esse puzzle",
            "confirmReplaceDailyBody": "Se começares o puzzle de hoje, perdes o que ficou por acabar.",
            "confirmRestartDailyBody": "Este puzzle volta ao início e perdes o progresso atual.",

            "stats": "Estatísticas",
            "statsWins": "Vitórias",
            "statsAverage": "Tempo médio",
            "statsFootnote": "As vitórias e a média contam a partir da versão 1.1.",
            "statsClassic": "Jogo livre",
            "statsDailyDone": "Resolvidos",
            "statsMastered": "Técnicas dominadas",

            "settings": "Definições",
            "language": "Idioma",
            "automatic": "Automático",
            "appearance": "Aparência",
            "themeSystem": "Sistema",
            "themeLight": "Claro",
            "themeDark": "Escuro",
            "gameSection": "Jogo",
            "haptics": "Vibração",
            "digitFirst": "Escolher primeiro o número",
            "digitFirstBody": "Toca num número e depois nas casas onde o queres pôr. Toca outra vez no número para o largar.",

            "confirmReplaceTitle": "Trocar de Partida?",
            "confirmReplaceBody": "Tens uma partida a meio. Se começares outra, perdes esse progresso.",
            "continueLevel": "Continuar o nível {n}",
            "backToMenu": "Voltar ao Menu",
            "finalHints": "Dicas usadas",
            "bestTime": "Melhor Tempo",
            "bestHints": "Menos Dicas",
            "newRecordTime": "Novo recorde!",
            "newRecordHints": "Novo recorde!",

            "confirmRestartTitle": "Começar Novo Jogo?",
            "confirmRestartBody": "Vais perder o progresso atual. O novo puzzle mantém a dificuldade.",
            "confirm": "Confirmar",
            "cancel": "Cancelar",

            "htpTitle": "Como Jogar",
            "htpIntro": "O objetivo é preencher a grelha 9x9 com os números de 1 a 9.",
            "htpRuleTitle": "A Regra",
            "htpRuleBody": "Cada linha, cada coluna e cada bloco 3x3 tem de conter todos os números de 1 a 9, sem repetições.",
            "htpGivenTitle": "Números Fixos",
            "htpGivenBody": "Os números já preenchidos no início são fixos e não podem ser alterados. Os restantes são preenchidos por ti.",
            "htpConflictTitle": "Conflitos",
            "htpConflictBody": "Se colocares um número que já existe na mesma linha, coluna ou bloco, essas células ficam destacadas a vermelho.",
            "htpNotesTitle": "Notas",
            "htpNotesBody": "Marca candidatos nas casas vazias, ou usa Preencher para os escrever todos de uma vez. Ao colocar um número, essa nota é removida da mesma linha, coluna e bloco. Anular também recupera essas notas.",
            "htpToolsTitle": "Ferramentas",
            "htpHintTool": "O primeiro toque dá uma pista grátis: onde olhar, sem preencher. O segundo (Revelar) preenche a casa e explica a dedução: um número errado primeiro; senão a técnica mais simples que resulte, dos únicos até ao X-Wing e ao Swordfish. Há 3, 4 ou 5 revelações por partida e uma usada continua a contar mesmo que anules a jogada.",
            "htpUndoTool": "Recupera o valor e as notas anteriores. Os últimos 200 movimentos ficam guardados ao sair e retomar. Erros e dicas usados continuam a contar.",
            "htpCloseButton": "Entendido",
        ],
        .en: [
            "mistakes": "Mistakes",
            "htpChallengeBody": "Each digit that differs from the solution counts as a mistake, even without a visible conflict. Add mistakes and hints: 0 earns 3 stars, 1 to 3 earns 2 stars, 4 or more earns 1 star. Time does not affect stars. Your best result for each level is kept.",
            "htpChallengeTitle": "Challenges and stars",
            "row": "Row", "column": "Column", "emptyCell": "empty", "fixedCell": "given", "conflictCell": "conflicting",
            "tapToContinue": "Tap to continue",
            "developedBy": "Developed by",
            "privacy": "Privacy Policy",

            "menuTag": "LEARN TO SOLVE",
            "menuSubtitle": "Play Sudoku and learn the techniques experts use, with hints that explain every step.",
            "play": "Play",
            "continueGame": "Continue",
            "howToPlay": "How to Play",

            "difficultyLabel": "Difficulty",
            "easy": "Easy",
            "medium": "Medium",
            "hard": "Hard",
            "expert": "Expert",

            "challenges": "Challenges",
            "challengesTitle": "Challenges",
            "challengesSubtitle": "Puzzles with fewer clues up to expert level. Replay levels to improve your stars.",
            "level": "Level",
            "locked": "Locked",
            "levelReached": "Level",
            "starsLabel": "Stars",
            "showEarlier": "Show earlier levels",
            "nextLevel": "Next Level",
            "backToLevels": "Back to Levels",
            "levelUnlocked": "New level unlocked!",
            "levelCompleteSuffix": "Complete!",

            "notes": "Notes",
            "erase": "Erase",
            "newGame": "New Game",
            "hint": "Hint",
            "undo": "Undo",
            "time": "Time",
            "moves": "Moves",
            "hintsLeft": "Hints",
            "noHintsLeft": "No more hints available.",
            "sound": "Sound",
            "reveal": "Reveal",
            "lineRow": "row {n}", "lineCol": "column {n}",
            "ofRow": "row {n}", "ofCol": "column {n}", "ofBox": "box {n}",
            "cellRef": "(row {r}, column {c})", "and": " and ",
            "elimPointing": "In box {b}, {d} can only go in {line}, so it leaves the rest of {line}.",
            "elimClaiming": "In {line}, {d} can only go in box {b}, so it leaves the other cells of that box.",
            "elimPair": "Cells {cells} only take {digits}, so those digits leave the other cells of {of}.",
            "elimTriple": "Naked triple: cells {cells} only take {digits}, so those digits leave the other cells of {of}.",
            "elimHiddenPair": "Hidden pair: in {of}, {digits} only fit in cells {cells}, so every other candidate leaves those two cells.",
            "elimXYWing": "XY-Wing: cell {p} can only be {x} or {y}. If it is {x}, cell {q} is {z}; if it is {y}, cell {r} is {z}. One of the two is always {z}, so {z} leaves the cells that see both.",
            "elimSwordfishRows": "Swordfish: in rows {lines}, {d} can only go in columns {cover}, so it leaves the other cells of those columns.",
            "elimSwordfishCols": "Swordfish: in columns {lines}, {d} can only go in rows {cover}, so it leaves the other cells of those rows.",
            "elimXWingRows": "X-Wing: in rows {a} and {b}, {d} can only go in columns {x} and {y}, so it leaves the other cells of those columns.",
            "elimXWingCols": "X-Wing: in columns {a} and {b}, {d} can only go in rows {x} and {y}, so it leaves the other cells of those rows.",
            "clueWrong": "There is a wrong digit in row {r}.",
            "clueHiddenBox": "Look at the highlighted box: {d} has only one possible cell.",
            "clueHiddenRow": "Look at row {r}: {d} has only one possible cell.",
            "clueHiddenCol": "Look at column {c}: {d} has only one possible cell.",
            "clueNaked": "Row {r} has a cell where only one digit fits.",
            "clueReveal": "No simple deduction applies right now.",
            "clueNext": "Press Reveal to fill the cell in (uses a hint).",
            "on": "on",
            "off": "off",
            "hintHiddenBox": "In the highlighted box, {d} only fits in row {r}, column {c}.",
            "hintHiddenRow": "In row {r}, {d} only fits in column {c}.",
            "hintHiddenCol": "In column {c}, {d} only fits in row {r}.",
            "hintNaked": "Row {r}, column {c}: only {d} is possible. Every other digit is already in its row, column or box.",
            "hintNakedLeft": "Row {r}, column {c}: only {d} is left. Every other candidate of that cell has been ruled out.",
            "hintWrong": "Row {r}, column {c} was wrong: the answer is {d}.",
            "hintReveal": "Row {r}, column {c}: no simple deduction applies here right now. The answer is {d}.",

            "winTitle": "Grid Complete!",
            "winSubtitle": "You solved the puzzle.",
            "playAgain": "Play Again",
            "techniquesUsed": "Techniques in this puzzle",
            "practiseNext": "Practise: {name}",
            "autoNotes": "Fill in",
            "autoNotesLabel": "Fill in all notes",
            "notesFilled": "Notes filled in. Undo brings back the previous ones.",

            "daily": "Daily Puzzle",
            "dailySubtitle": "A new puzzle every day, the same for everyone. Easy on Monday, Expert at the weekend.",
            "dailyPlay": "Play today's puzzle",
            "dailyContinue": "Continue today's puzzle",
            "dailyDone": "Today's puzzle is solved. Come back tomorrow!",
            "dailyDoneShort": "done",
            "dailyNotDone": "not done",
            "streak": "Day streak",
            "bestStreak": "Best streak",
            "confirmRestartDailyTitle": "Restart the Puzzle?",
            "back": "Back",
            "shareResult": "Share result",
            "dailyShareText": "iSudoku, puzzle of {date}\n⏱ {time} · 💡 Hints: {hints} · 🔥 Day streak: {streak}\nhttps://apps.apple.com/app/id6827277279",
            "dailyPending": "You left the puzzle of {date} unfinished. You can still finish it, and it counts for that day.",
            "dailyPendingContinue": "Continue that puzzle",
            "confirmReplaceDailyBody": "Starting today's puzzle loses the one you left unfinished.",
            "confirmRestartDailyBody": "This puzzle goes back to the start and you lose your current progress.",

            "stats": "Statistics",
            "statsWins": "Wins",
            "statsAverage": "Average time",
            "statsFootnote": "Wins and averages are counted from version 1.1 on.",
            "statsClassic": "Free play",
            "statsDailyDone": "Solved",
            "statsMastered": "Techniques mastered",

            "settings": "Settings",
            "language": "Language",
            "automatic": "Automatic",
            "appearance": "Appearance",
            "themeSystem": "System",
            "themeLight": "Light",
            "themeDark": "Dark",
            "gameSection": "Game",
            "haptics": "Vibration",
            "digitFirst": "Pick the digit first",
            "digitFirstBody": "Tap a digit, then the cells where you want it. Tap the digit again to let go of it.",

            "confirmReplaceTitle": "Start Another Game?",
            "confirmReplaceBody": "You have a game in progress. Starting another one loses that progress.",
            "continueLevel": "Continue level {n}",
            "backToMenu": "Back to Menu",
            "finalHints": "Hints used",
            "bestTime": "Best Time",
            "bestHints": "Fewest Hints",
            "newRecordTime": "New record!",
            "newRecordHints": "New record!",

            "confirmRestartTitle": "Start a New Game?",
            "confirmRestartBody": "You'll lose your current progress. The new puzzle keeps the same difficulty.",
            "confirm": "Confirm",
            "cancel": "Cancel",

            "htpTitle": "How to Play",
            "htpIntro": "The goal is to fill the 9x9 grid with the digits 1 through 9.",
            "htpRuleTitle": "The Rule",
            "htpRuleBody": "Every row, every column and every 3x3 box must contain each digit from 1 to 9 exactly once.",
            "htpGivenTitle": "Given Numbers",
            "htpGivenBody": "Numbers already filled in at the start are fixed and cannot be changed. The rest are yours to fill.",
            "htpConflictTitle": "Conflicts",
            "htpConflictBody": "If you place a number that already exists in the same row, column or box, those cells are highlighted in red.",
            "htpNotesTitle": "Notes",
            "htpNotesBody": "Mark candidates in empty cells, or use Fill in to write them all at once. Placing a digit removes that note from its row, column and box. Undo also restores those notes.",
            "htpToolsTitle": "Tools",
            "htpHintTool": "The first tap gives a free clue: where to look, without filling anything. The second (Reveal) fills the cell and explains the deduction: a wrong digit first; otherwise the simplest technique that works, from singles up to X-Wing and Swordfish. Each game has 3, 4 or 5 reveals and a used one still counts even if you undo the move.",
            "htpUndoTool": "Restores the previous value and notes. The last 200 moves are saved when you leave and resume. Mistakes and used hints still count.",
            "htpCloseButton": "Got It",
        ],
    ]
}
