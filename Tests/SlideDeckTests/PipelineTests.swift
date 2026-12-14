import XCTest
@testable import SlideDeck

final class PipelineTests: XCTestCase {
    func testSlideSplitAndConfig() throws {
        let md = """
        ---
        theme: serif
        transition: zoom
        autoSlide: 6000
        ---

        # 标题页
        副标题

        <!-- 备注：开场白 -->

        ---
        ## 第二页

        - a
        - b
        """
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 2)
        XCTAssertTrue(deck.slides[0].html.contains("<h1"))
        XCTAssertEqual(deck.slides[0].notes, ["备注：开场白"])
        // cmark runs with CMARK_OPT_SOURCEPOS → tags carry data-sourcepos,
        // so match loosely (`<li` + `>a</li>`), not `<li>a</li>`.
        XCTAssertTrue(deck.slides[1].html.contains("<li"))
        XCTAssertTrue(deck.slides[1].html.contains(">a</li>"))
        // config passthrough
        let json = String(decoding: try JSONEncoder().encode(deck), as: UTF8.self)
        XCTAssertTrue(json.contains("serif"))
        XCTAssertTrue(json.contains("6000"))
    }

    func testCmarkGFMFeatures() {
        let html = MarkdownPipeline.cmarkToHTML("a ~~s~~ **b** `c`\n\n| x | y |\n|---|---|\n| 1 | 2 |")
        XCTAssertTrue(html.contains("<del>s</del>"))
        XCTAssertTrue(html.contains("<strong>b</strong>"))
        XCTAssertTrue(html.contains("<code>c</code>"))
        // data-sourcepos on the tag again; match loosely
        XCTAssertTrue(html.contains("<table"))
    }

    func testNotesAsideInjection() {
        let md = "页一\n\n<!-- 强调这一点 -->\n"
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 1)
        XCTAssertTrue(deck.slides[0].html.contains("<aside class=\"notes\">强调这一点</aside>"))
    }

    func testSlideMetaComment() {
        let md = """
        <!-- .slide: data-background="#222" -->
        内容
        """
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 1)
        XCTAssertEqual(deck.slides[0].meta["data-background"], "#222")
        XCTAssertFalse(deck.slides[0].html.contains(".slide:"))
    }

    func testEmptySlidesSkipped() {
        let md = "页一\n\n---\n\n---\n\n页二\n"
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 2)
    }
}
