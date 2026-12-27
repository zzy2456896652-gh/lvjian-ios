import Foundation

struct LoadedContent {
    let framework: FrameworkFile
    let cards: [Card]
}

/// 读取并校验 App 内置的 cards_v1.json / framework_v1.json。
enum ContentLoader {
    static func loadAll() throws -> LoadedContent {
        let bundle = ResourceBundle.bundle
        guard let fwURL = bundle.url(forResource: "framework_v1", withExtension: "json") else {
            throw ContentError("缺少内置文件 framework_v1.json，请重新安装应用")
        }
        guard let cardsURL = bundle.url(forResource: "cards_v1", withExtension: "json") else {
            throw ContentError("缺少内置文件 cards_v1.json，请重新安装应用")
        }
        let framework: FrameworkFile
        do {
            framework = try JSONDecoder().decode(FrameworkFile.self, from: try Data(contentsOf: fwURL))
        } catch {
            throw ContentError("知识框架数据解析失败：\(error.localizedDescription)")
        }
        let cardsFile: CardsFile
        do {
            cardsFile = try JSONDecoder().decode(CardsFile.self, from: try Data(contentsOf: cardsURL))
        } catch {
            throw ContentError("卡片库数据解析失败：\(error.localizedDescription)")
        }
        let errors = SeedValidator.validateHeader(cardsFile) + SeedValidator.validate(cardsFile.cards, framework)
        if !errors.isEmpty {
            throw ContentError(errors.joined(separator: "\n"))
        }
        return LoadedContent(framework: framework, cards: cardsFile.cards)
    }
}
