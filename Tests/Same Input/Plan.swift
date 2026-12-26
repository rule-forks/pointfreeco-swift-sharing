import Foundation

/// What stands at a path, and what a program then does with a shared value that is kept there.
struct Plan {
    enum Start: String, CaseIterable {
        case missing, empty, stub, text, broken, folder, link, dangling, hard, private_, executable, readOnly, unreadable
        case orphan, below, astray, closed, long, spaced
    }

    enum Step {
        case set(String)
        case load
        case save
        case write(String)
    }

    var start: Start
    var content: String
    var initial: String
    var steps: [Step]
}

extension Plan {
    init(_ random: inout Random) {
        func word() -> String {
            switch random.number(1...12) {
            case 1: ""
            case 2: "\0"
            case 3: "é 語 \u{1F600}"
            case 4: String(repeating: "long ", count: random.number(1_000...30_000))
            case 5: "broken"
            default: "value \(random.number(0...999))"
            }
        }
        start = random.pick(Start.allCases)
        content = word()
        initial = "initial"
        steps = (0..<random.number(1...4)).map { _ in
            switch random.number(1...10) {
            case 1...5: .set(word())
            case 6...7: .load
            case 8: .save
            default: .write(word())
            }
        }
    }

    var text: String {
        "\(start.rawValue) \(content.prefix(20)) \(content.utf8.count) \(steps.map(\.text).joined(separator: ", "))"
    }

    static let causes: [(name: String, without: (Plan) -> Plan)] = [
        (
            "a link in the place of the file",
            { plan in
                var plan = plan
                if plan.start == .link || plan.start == .dangling { plan.start = .text }
                return plan
            }
        ),
        (
            "a folder in the place of the file",
            { plan in
                var plan = plan
                if plan.start == .folder { plan.start = .text }
                return plan
            }
        ),
        (
            "a link to nothing in the place of the folder",
            { plan in
                var plan = plan
                if plan.start == .astray { plan.start = .orphan }
                return plan
            }
        ),
    ]
}

extension Plan.Step {
    var text: String {
        switch self {
        case .set(let word): "set \(word.prefix(20)) \(word.utf8.count)"
        case .load: "load"
        case .save: "save"
        case .write(let word): "write \(word.prefix(20)) \(word.utf8.count)"
        }
    }
}
