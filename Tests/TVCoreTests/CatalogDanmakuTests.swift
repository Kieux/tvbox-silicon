import Foundation
import Testing
@testable import TVCore

@Test func catalogAutomaticDanmakuRequiresOneUnambiguousTitleAndSeason() {
    let original = CatalogDanmakuAnime(id: "1", title: "葬送的芙莉莲", type: "TV")
    let otherSeason = CatalogDanmakuAnime(id: "2", title: "葬送的芙莉莲 第2季", type: "TV")
    #expect(CatalogDanmakuMatcher.anime(title: " 葬送的芙莉莲 ", in: [otherSeason, original])?.id == "1")
    #expect(CatalogDanmakuMatcher.anime(title: "不存在", in: [original]) == nil)
    #expect(CatalogDanmakuMatcher.anime(title: "葬送的芙莉莲", in: [original, CatalogDanmakuAnime(id: "3", title: original.title, type: "Movie")]) == nil)
}

// A provider title that differs by a typo or naming variant may still match, but only as
// one clear winner: Dice similarity at least 0.80, leading the runner-up by at least 0.10,
// with season and title numbers and split/edition qualifiers in agreement.
@Test func catalogAutomaticDanmakuFallsBackToOneClearFuzzyTitleMatch() {
    func candidates(_ title: String, year: String? = nil, source: DanmakuProvider = .automatic,
                    _ results: [CatalogDanmakuAnime]) -> [String] {
        CatalogDanmakuMatcher.animeCandidates(title: title, year: year, source: source, in: results)
            .map { anime in anime.id }
    }
    func result(_ id: String, _ title: String, source: String = "bilibili",
                year: String? = nil) -> CatalogDanmakuAnime {
        CatalogDanmakuAnime(id: id, title: title, source: source, year: year)
    }

    // An exact title always wins; the fuzzy fallback only runs with no exact match.
    #expect(candidates("abcdefghij", [result("exact", "abcdefghij"),
                                       result("fuzzy", "abcdefghix")]) == ["exact"])
    // Ambiguous exact years stay ambiguous instead of falling through to a fuzzy winner.
    #expect(candidates("abcdefghij", [result("old", "abcdefghij", year: "2020"),
                                       result("new", "abcdefghij", year: "2024"),
                                       result("fuzzy", "abcdefghix", year: "2020")]) == [])

    // Dice similarity of exactly 0.80 is enough for a lone candidate.
    #expect(candidates("葬送的芙莉莲", [result("boundary", "葬送的芙莉连"),
                                         result("far", "完全不同的作品")]) == ["boundary"])
    // Below 0.80, and short titles where one character is most of the title, never match.
    #expect(candidates("葬送的芙莉莲", [result("below", "葬送的莲")]) == [])
    #expect(candidates("三体", [result("short", "三体人")]) == [])

    // The winner must lead the runner-up by 0.10: 0.89 against 0.78 passes,
    // 0.89 against 0.83 and an equal top score do not.
    #expect(candidates("abcdefghij", [result("best", "abcdefghix"),
                                       result("runner", "abcdefghxy")]) == ["best"])
    let longTitle = "甲乙丙丁戊己庚辛壬癸子丑寅卯辰巳午未申"
    #expect(candidates(longTitle, [result("best", "甲乙丙丁戊己庚辛壬癸子丑寅卯龙巳午未申"),
                                    result("runner", "甲乙丙丁戊己庚辛壬癸子丑寅卯龙巳午未酉")]) == [])
    #expect(candidates("abcdefghij", [result("one", "abcdefghix"),
                                       result("two", "abcdefghix")]) == [])
    // A duplicated row is not its own runner-up.
    #expect(candidates("abcdefghij", [result("best", "abcdefghix"),
                                       result("best", "abcdefghix")]) == ["best"])

    // Season numbers must agree however they are written, and the season unit matters.
    #expect(candidates("某部作品的长标题第二季", [result("season", "某部作品的长标题第2季")]) == ["season"])
    #expect(candidates("某部作品的长标题第二季", [result("season", "某部作品的长标题第三季")]) == [])
    #expect(candidates("某部作品的长标题第二季", [result("cour", "某部作品的长标题第2期")]) == [])
    #expect(candidates("某部作品的长标题", [result("season", "某部作品的长标题第2季")]) == [])
    #expect(candidates("abcdefghij Season 2", [result("season", "abcdefghij Season II")]) == ["season"])
    #expect(candidates("abcdefghij Part II", [result("part", "abcdefghij Part 2")]) == ["part"])
    #expect(candidates("abcdefghij Part II", [result("part", "abcdefghij Part III")]) == [])

    // Other numbers in the title must agree too, in Arabic or Chinese numerals.
    #expect(candidates("abcdefghij2", [result("number", "abcdefghij3")]) == [])
    #expect(candidates("abcdefghij02", [result("number", "abcdefghij2")]) == ["number"])
    #expect(candidates("三人行必有我师焉", [result("number", "四人行必有我师焉")]) == [])

    // Split and edition qualifiers must agree.
    #expect(candidates("某部作品的长标题剧场版", [result("tv", "某部作品的长标题")]) == [])
    #expect(candidates("某部作品的长标题剧场版", [result("movie", "某部作品的长标提剧场版")]) == ["movie"])

    // Year and provider filters apply to fuzzy matches exactly as to exact ones.
    #expect(candidates("葬送的芙莉莲", year: "2024", [result("dated", "葬送的芙莉连", year: "2023")]) == [])
    #expect(candidates("葬送的芙莉莲", year: "2023", [result("dated", "葬送的芙莉连", year: "2023")]) == ["dated"])
    #expect(candidates("葬送的芙莉莲", year: "2024", [result("dated", "葬送的芙莉连 (2023)")]) == [])
    #expect(candidates("葬送的芙莉莲", source: .bilibili,
                       [result("other", "葬送的芙莉连", source: "tencent")]) == [])
    #expect(candidates("葬送的芙莉莲", source: .bilibili,
                       [result("aggregated", "葬送的芙莉连", source: "aggregator")]) == ["aggregated"])
}

@Test func catalogAutomaticDanmakuUnderstandsEpisodeNumbersWithoutGuessingSpecialsOrQuality() {
    for (name, expected) in [("1",1), ("第01集",1), ("第十二话",12), ("第两百零一集",201), ("EP. 02",2), ("Episode 3 - title",3)] {
        #expect(CatalogDanmakuMatcher.episodeNumber(name) == expected)
    }
    for name in ["1080P", "OVA1", "SP1", "S02E01", "正片", "0", "未知"] {
        #expect(CatalogDanmakuMatcher.episodeNumber(name) == nil)
    }
}

@Test func catalogAutomaticDanmakuReadsBareEMarkersInDriveFileNames() {
    // Drive sources pass a whole file name as the episode (#3369); a bare E/EP marker is unambiguous.
    for (name, expected) in [("E14", 14), ("EP14", 14), ("e08", 8), ("[5.1GB]E14.mkv【谷YU2026】", 14)] {
        #expect(CatalogDanmakuMatcher.episodeNumber(name) == expected)
    }
    // A season number still must not be guessed: sizes, years and S##E## stay unmatched.
    for name in ["[5.1GB]S01E08.mkv", "谷YU2026", "5.1GB", "1080P"] {
        #expect(CatalogDanmakuMatcher.episodeNumber(name) == nil)
    }
}

@Test func catalogAutomaticDanmakuMatchesCurrentEpisodeAndKeepsMissingTracksEmpty() {
    let episodes = [CatalogDanmakuEpisode(id: "1", title: "第1话 冒险结束"), CatalogDanmakuEpisode(id: "2", title: "第2话")]
    #expect(CatalogDanmakuMatcher.episode(name: "第 2 集", in: episodes)?.id == "2")
    #expect(CatalogDanmakuMatcher.episode(name: "3", in: episodes) == nil)
    #expect(CatalogDanmakuMatcher.episode(name: "正片", in: episodes) == nil)
    #expect(CatalogDanmakuMatcher.episode(name: "正片", in: [episodes[0]])?.id == "1")
    #expect(CatalogDanmakuMatcher.episode(name: "1", in: [episodes[0], CatalogDanmakuEpisode(id: "3", title: "第1话 其他版本")]) == nil)
}

@Test func catalogDanmakuRejectsMalformedRowsAndDoesNotConfuseColorWithFontSize() throws {
    let data = Data(#"""
    {"comments":[
      {"p":"2.52,5,16711680,user","m":"红色顶部"},
      {"p":"1.0,1,65280,user","m":"绿色滚动"},
      {"p":"1.0,1,65280,user","m":"绿色滚动"},
      {"p":"-1,1,0,user","m":"invalid"},
      {"p":"nan,1,0,user","m":"invalid"},
      {"p":"3,7,0,user","m":"unsupported advanced animation"},
      {"p":"3,4,255,user","m":"   "},
      {"p":"4,4,255,user","m":"蓝色底部"}]}
    """#.utf8)
    let comments = try CatalogDanmakuParser.parse(data)
    #expect(comments.count == 3)
    #expect(comments.map(\.time) == [1, 2.52, 4])
    #expect(comments.map(\.color) == [0x00ff00, 0xff0000, 0x0000ff])
    #expect(comments.map(\.mode) == [.scroll, .top, .bottom])
    #expect(throws: (any Error).self) { try CatalogDanmakuParser.parse(Data("<html>error</html>".utf8)) }
    #expect(throws: (any Error).self) { try CatalogDanmakuParser.parse(Data(repeating: 0, count: CatalogDanmakuParser.maximumBytes + 1)) }
}

/// A busy episode's file over the old 8 MB cap still loads instead of failing outright (#4209).
@Test func catalogDanmakuFileOverTheOldCapLoads() throws {
    // ~9 MB of XML comments, just over the old cap: it parses and thins to the comment limit.
    let rows = (0..<60_000).map { "<d p=\"\(Double($0) * 0.05),1,25,16777215\">\(String(repeating: "x", count: 120))</d>" }
    let data = Data(("<i>" + rows.joined() + "</i>").utf8)
    #expect(data.count > 8 * 1024 * 1024)
    let comments = try CatalogDanmakuParser.parse(data)
    #expect(comments.count <= CatalogDanmakuParser.maximumComments)
    #expect(comments.count > CatalogDanmakuParser.maximumComments - 500)
}

/// A list longer than the limit keeps comments to the end of the episode, thinning only the busy stretches (#1061).
@Test func catalogDanmakuOverTheLimitStillReachesTheEnd() throws {
    // 40,000 comments over 40 minutes in posting order, then 10 in a quiet stretch at the end.
    let busy = (0..<40_000).map { (time: Double($0) * 0.06, text: "c\($0)") }
    let quiet = (0..<10).map { (time: 3_000 + Double($0) * 4.5, text: "q\($0)") }
    let rows = busy + quiet
    let json = Data(("{\"comments\":[" + rows.map { "{\"p\":\"\($0.time),1,16777215,u\",\"m\":\"\($0.text)\"}" }.joined(separator: ",") + "]}").utf8)
    let xml = Data(("<i>" + rows.map { "<d p=\"\($0.time),1,25,16777215\">\($0.text)</d>" }.joined() + "</i>").utf8)
    for data in [json, xml] {
        let comments = try CatalogDanmakuParser.parse(data)
        #expect(comments.count <= CatalogDanmakuParser.maximumComments)
        #expect(comments.count > CatalogDanmakuParser.maximumComments - 500)
        #expect(comments.map(\.time) == comments.map(\.time).sorted())
        // Every 5-second stretch of the busy part still has comments, up to its last minute.
        let stretches = Set(comments.filter { $0.time < 2_400 }.map { Int($0.time / 5) })
        #expect(stretches.count == 480)
        // The quiet stretch keeps all of its comments.
        #expect(comments.filter { $0.text.hasPrefix("q") }.count == 10)
    }
}

@Test func catalogDanmakuAcceptsSelfHostedPrefixWithoutDuplicatingAPIVersion() throws {
    let client = try CatalogDanmakuClient(address: "https://example.com/private-prefix/api/v2/")
    #expect(client.server.absoluteString == "https://example.com/private-prefix")
    #expect(throws: (any Error).self) { try CatalogDanmakuClient(address: "https://example.com/?token=example") }
    #expect(throws: (any Error).self) { try CatalogDanmakuClient(address: "https://name:password@example.com") }
}

@Test func catalogBilibiliXMLKeepsColorAndEscapedTextAndRejectsEntityDefinitions() throws {
    let data = Data(#"<?xml version="1.0"?><i><d p="2.5,1,25,16711680,0,0,user,1">A &amp; B</d><d p="4,4,25,255,0,0,u,2">底部</d></i>"#.utf8)
    let comments = try CatalogDanmakuParser.parse(data)
    #expect(comments.count == 2)
    #expect(comments.first?.color == 0xff0000)
    #expect(comments.first?.text == "A & B")
    #expect(comments.last?.mode == .bottom)
    #expect(throws: (any Error).self) { try CatalogDanmakuParser.parse(Data("<!DOCTYPE i [<!ENTITY x 'text'>]><i/>".utf8)) }
    #expect(throws: (any Error).self) { try CatalogDanmakuParser.parse(Data("<i><d>broken".utf8)) }
}
