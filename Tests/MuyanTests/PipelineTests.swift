import XCTest
@testable import Muyan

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

    func testSlideIndexForCursor() {
        let md = """
        ---
        theme: black
        ---

        # A
        text a

        ---
        ## B
        text b

        ---

        ---
        ## C
        """
        let ns = md as NSString
        // inside frontmatter → first slide
        XCTAssertEqual(MarkdownPipeline.slideIndex(forUTF16Offset: 5, in: md), 0)
        // "text a" → slide 0
        XCTAssertEqual(MarkdownPipeline.slideIndex(forUTF16Offset: ns.range(of: "text a").location, in: md), 0)
        // "text b" → slide 1
        XCTAssertEqual(MarkdownPipeline.slideIndex(forUTF16Offset: ns.range(of: "text b").location, in: md), 1)
        // "## C" → slide 2 (the empty group in between renders nothing)
        XCTAssertEqual(MarkdownPipeline.slideIndex(forUTF16Offset: ns.range(of: "## C").location, in: md), 2)
        // cursor sitting on a separator line belongs to the next slide
        let afterA = ns.range(of: "text a").location
        let sep2 = ns.range(of: "---", options: [],
                            range: NSRange(location: afterA, length: ns.length - afterA))
        XCTAssertEqual(MarkdownPipeline.slideIndex(forUTF16Offset: sep2.location, in: md), 1)
        // end of file → last slide
        XCTAssertEqual(MarkdownPipeline.slideIndex(forUTF16Offset: ns.length, in: md), 2)
    }

    func testDeckTemplates() {
        // every template stamps the chosen config and renders
        for t in DeckTemplates.all {
            let md = t.build("moon", "fade")
            XCTAssertTrue(md.contains("theme: moon"), t.id)
            XCTAssertTrue(md.contains("transition: fade"), t.id)
            XCTAssertGreaterThanOrEqual(MarkdownPipeline.render(text: md).slides.count, 1, t.id)
        }
        // Novice templates must let the chosen theme paint the cover; no
        // hard-coded cover gradients should override it.
        for t in DeckTemplates.all where t.id.hasPrefix("novice-") {
            let md = t.build("beige", "fade")
            let d = MarkdownPipeline.render(text: md)
            XCTAssertFalse(d.slides[0].html.contains("muyan-bg-gradient"), t.id)
            XCTAssertTrue(d.slides[0].meta["class"]?.contains("layout-cover") == true, t.id)
            // Beginner templates stay simple: plain frontmatter, no wrapper or redundant size.
            XCTAssertFalse(md.contains("muyan:\n  version"), t.id)
            XCTAssertFalse(md.contains("size:"), t.id)
        }
        // 经典结构 = 5 slides
        let classic = DeckTemplates.all.first { $0.id == "classic" }!
        XCTAssertEqual(MarkdownPipeline.render(text: classic.build("black", "slide")).slides.count, 5)
        // preview text renders one slide, config applied
        let deck = MarkdownPipeline.render(text: DeckTemplates.previewText(theme: "night", transition: "zoom"))
        XCTAssertEqual(deck.slides.count, 1)
        XCTAssertTrue(deck.slides[0].html.contains("<h1"))
    }

    func testUpdateFrontmatter() {
        // patch existing key, keep the rest
        let a = """
        ---
        theme: black
        transition: slide
        slideNumber: c/t
        ---

        # A
        """
        let b = MarkdownPipeline.updateFrontmatter(in: a, updates: ["theme": "moon"])
        XCTAssertTrue(b.contains("theme: moon"))
        XCTAssertTrue(b.contains("transition: slide"))
        XCTAssertTrue(b.contains("slideNumber: c/t"))
        XCTAssertTrue(b.contains("# A"))
        // add a missing key inside the block
        let c = MarkdownPipeline.updateFrontmatter(in: a, updates: ["autoSlide": "3000"])
        XCTAssertTrue(c.contains("autoSlide: 3000"))
        XCTAssertTrue(c.contains("theme: black"))
        // no frontmatter → one is created, body untouched
        let d = MarkdownPipeline.updateFrontmatter(in: "# Only body", updates: ["theme": "night"])
        XCTAssertTrue(d.hasPrefix("---"))
        XCTAssertEqual(MarkdownPipeline.render(text: d).slides.count, 1)
        // slide count unchanged after theme swap
        XCTAssertEqual(MarkdownPipeline.render(text: a).slides.count,
                       MarkdownPipeline.render(text: b).slides.count)
    }

    func testDeckSettingsCardFrontmatterWriteBack() {
        let original = """
        ---
        muyan:
          version: 1
          theme: league
        ---

        # A

        body
        """
        let updated = MarkdownPipeline.updateDeckConfig(in: original, updates: [
            "theme": "gaia", "width": "1024", "height": "768",
            "transition": "fade", "slideNumber": "c/t", "autoSlide": "5000",
        ])
        XCTAssertTrue(updated.contains("  theme: gaia"))
        XCTAssertTrue(updated.contains("  size: \"1024x768\""))
        XCTAssertTrue(updated.contains("  transition: fade"))
        XCTAssertTrue(updated.contains("  slideNumber: c/t"))
        XCTAssertTrue(updated.contains("  autoSlide: 5000"))
        XCTAssertTrue(updated.contains("# A\n\nbody"))
        XCTAssertFalse(updated.contains("\ntheme: gaia\n---"))
        let deck = MarkdownPipeline.render(text: updated)
        XCTAssertEqual(deck.slides.count, 1)
        XCTAssertEqual(deck.config["theme"]?.value as? String, "gaia")
        XCTAssertEqual((deck.config["width"]?.value as? NSNumber)?.intValue, 1024)
        XCTAssertEqual((deck.config["height"]?.value as? NSNumber)?.intValue, 768)
        XCTAssertEqual(deck.config["transition"]?.value as? String, "fade")
        XCTAssertEqual(deck.config["slideNumber"]?.value as? String, "c/t")
        XCTAssertEqual((deck.config["autoSlide"]?.value as? NSNumber)?.intValue, 5000)

        // Turning numbers off and switching back to 16:9 rewrites the same keys.
        let off = MarkdownPipeline.updateDeckConfig(in: updated, updates: [
            "slideNumber": "", "width": "1280", "height": "720",
        ])
        XCTAssertTrue(off.contains("  slideNumber: false"))
        XCTAssertTrue(off.contains("  size: \"1280x720\""))
        let deck2 = MarkdownPipeline.render(text: off)
        XCTAssertEqual(deck2.config["slideNumber"]?.value as? Bool, false)
        XCTAssertEqual((deck2.config["width"]?.value as? NSNumber)?.intValue, 1280)
        XCTAssertEqual((deck2.config["height"]?.value as? NSNumber)?.intValue, 720)
    }

    func testThemeDiscovery() {
        let list = DeckTemplates.themes()
        XCTAssertGreaterThanOrEqual(list.count, 11)
        for id in ["beige","black","blood","league","moon","night","serif","simple","sky","solarized","white"] {
            XCTAssertTrue(list.contains { $0.id == id }, id)
        }
        // transitions: the full official set
        let trs = DeckTemplates.transitions.map(\.id)
        XCTAssertEqual(Set(trs), ["none","fade","slide","convex","concave","zoom"])
    }

    func testTemplateUsesSettingsDefaults() {
        let original = SettingsStore.defaultSlideNumber
        SettingsStore.defaultSlideNumber = "c"
        let md = DeckTemplates.all[0].build("moon", "fade")
        XCTAssertTrue(md.contains("slideNumber: c"))
        SettingsStore.defaultSlideNumber = original
    }

    func testMarkdownEditingHelpers() {
        // wrap selected text
        let b = MarkdownEditing.bold("hello", range: NSRange(location: 0, length: 5))
        XCTAssertEqual(b.text, "**hello**")
        XCTAssertEqual(b.selection.location, 7)
        // empty selection inserts the pair, caret in the middle
        let i = MarkdownEditing.italic("ab", range: NSRange(location: 1, length: 0))
        XCTAssertEqual(i.text, "a**b")
        XCTAssertEqual(i.selection.location, 2)
        // link with empty url puts the caret inside the parens
        let l = MarkdownEditing.link("x", range: NSRange(location: 0, length: 1))
        XCTAssertEqual(l.text, "[x]()")
        XCTAssertEqual(l.selection.location, 4)
        // list continuation
        XCTAssertEqual(MarkdownEditing.listContinuation(forLine: "- item"), "\n- ")
        XCTAssertEqual(MarkdownEditing.listContinuation(forLine: "  2. two"), "\n  3. ")
        XCTAssertEqual(MarkdownEditing.listContinuation(forLine: "- "), "")
        XCTAssertNil(MarkdownEditing.listContinuation(forLine: "plain"))
        // word count: latin runs + CJK chars
        XCTAssertEqual(MarkdownEditing.wordCount("hello world 你好"), 4)
        XCTAssertEqual(MarkdownEditing.wordCount(""), 0)
        // templates
        XCTAssertTrue(MarkdownEditing.table().contains("---|"))
        XCTAssertTrue(MarkdownEditing.codeBlock(language: "swift").contains("```swift"))
        XCTAssertEqual(MarkdownEditing.slideBreak(), "\n---\n\n")
    }

    func testUpdateNote() {
        let md = """
        ---
        theme: black
        ---

        # A
        text a

        <!-- 旧备注 -->

        ---
        ## B
        text b
        """
        // replace existing comment on slide 0
        let replaced = MarkdownPipeline.updateNote(in: md, slideIndex: 0, note: "新备注")
        XCTAssertTrue(replaced.contains("<!-- 新备注 -->"))
        XCTAssertFalse(replaced.contains("旧备注"))
        XCTAssertEqual(MarkdownPipeline.render(text: replaced).slides.count, 2)
        // append when missing (slide 1)
        let appended = MarkdownPipeline.updateNote(in: md, slideIndex: 1, note: "B 的备注")
        XCTAssertTrue(appended.contains("<!-- B 的备注 -->"))
        // clear on empty
        let cleared = MarkdownPipeline.updateNote(in: md, slideIndex: 0, note: "")
        XCTAssertFalse(cleared.contains("旧备注"))
        // other slide untouched
        XCTAssertTrue(replaced.contains("text b"))
        XCTAssertTrue(replaced.contains("theme: black"))
    }

    func testSlideStartOffset() {
        let md = """
        ---
        theme: black
        ---
        # A
        body a
        ---
        ## B
        body b
        """
        let ns = md as NSString
        XCTAssertEqual(MarkdownPipeline.slideStartOffset(0, in: md), ns.range(of: "# A").location)
        XCTAssertEqual(MarkdownPipeline.slideStartOffset(1, in: md), ns.range(of: "## B").location)
        XCTAssertNil(MarkdownPipeline.slideStartOffset(5, in: md))
    }

    func testSlideTitlesAndLineMapping() {
        let md = """
        ---
        theme: black
        ---
        # First
        body
        ---
        ## Second
        text
        """
        let titles = MarkdownPipeline.slideTitles(in: md)
        XCTAssertEqual(titles.count, 2)
        XCTAssertEqual(titles[0].title, "First")
        XCTAssertEqual(titles[1].title, "Second")
        let ns = md as NSString
        XCTAssertEqual(titles[1].offset, ns.range(of: "## Second").location)
        // line <-> offset mapping (1-based)
        XCTAssertEqual(MarkdownEditing.utf16Offset(ofLine: 2, in: "ab\ncd"), 3)
        XCTAssertEqual(MarkdownEditing.utf16Offset(ofLine: 1, in: "ab\ncd"), 0)
        XCTAssertEqual(MarkdownEditing.lineNumber(at: 3, in: "ab\ncd"), 2)
        XCTAssertEqual(MarkdownEditing.lineNumber(at: 0, in: "ab\ncd"), 1)
    }

    func testCleanupOnSave() {
        let dirty = "a  \n\n\n\nb\t\n\n"
        XCTAssertEqual(MarkdownEditing.cleanup(dirty), "a\n\nb\n")
        XCTAssertEqual(MarkdownEditing.cleanup("ok\n"), "ok\n")
    }

    func testMoveSlide() {
        let md = """
        ---
        theme: white
        ---
        # A
        a1

        ---
        # B
        b1

        ---
        # C
        c1
        """
        let moved = MarkdownPipeline.moveSlide(from: 0, to: 2, in: md)
        let titles = MarkdownPipeline.slideTitles(in: moved).map(\.title)
        XCTAssertEqual(titles, ["B", "C", "A"])
        XCTAssertEqual(MarkdownPipeline.render(text: moved).slides.count, 3)
        XCTAssertTrue(moved.contains("theme: white"))
        XCTAssertEqual(MarkdownPipeline.moveSlide(from: 1, to: 1, in: md), md)
    }

    func testFrontmatterCompletions() {
        let md = "---\ntheme: ni\ntransition: sl\nslideNumber: \n---\n# body\n"
        let ns = md as NSString
        let themeCaret = ns.range(of: "ni").location + 2
        let themes = MarkdownEditing.frontmatterCompletions(
            in: md, caretOffset: themeCaret,
            themeIDs: ["black", "night", "white"], transitionIDs: ["slide", "fade"])
        XCTAssertEqual(themes, ["night"])
        let transCaret = ns.range(of: "sl").location + 2
        let trans = MarkdownEditing.frontmatterCompletions(
            in: md, caretOffset: transCaret,
            themeIDs: ["black", "night"], transitionIDs: ["slide", "fade"])
        XCTAssertEqual(trans, ["slide"])
        // outside frontmatter → nil
        let bodyCaret = ns.range(of: "# body").location + 2
        XCTAssertNil(MarkdownEditing.frontmatterCompletions(
            in: md, caretOffset: bodyCaret, themeIDs: ["black"], transitionIDs: ["slide"]))
    }

    func testReplaceSlideOnlyTouchesTarget() {
        let md = """
        ---
        theme: white
        ---
        # A
        a1

        ---
        # B
        b1

        ---
        # C
        c1
        """
        let source = MarkdownPipeline.slideSource(1, in: md)
        XCTAssertEqual(source, "# B\nb1")
        let updated = MarkdownPipeline.replaceSlide(1, with: "# B\nb2\n\n图片后补", in: md)
        XCTAssertTrue(updated.contains("b2"))
        XCTAssertTrue(updated.contains("图片后补"))
        XCTAssertTrue(updated.contains("a1"))
        XCTAssertTrue(updated.contains("c1"))
        XCTAssertTrue(updated.contains("theme: white"))
        XCTAssertEqual(MarkdownPipeline.render(text: updated).slides.count, 3)
        let titles = MarkdownPipeline.slideTitles(in: updated).map(\.title)
        XCTAssertEqual(titles, ["A", "B", "C"])
        // out-of-range is a no-op
        XCTAssertEqual(MarkdownPipeline.replaceSlide(9, with: "x", in: md), md)
    }

    func testEmptySlidesSkipped() {
        let md = "页一\n\n---\n\n---\n\n页二\n"
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 2)
    }

    func testMarpDirectivesAndCarry() {
        let md = """
        ---
        marp: true
        theme: gaia
        paginate: true
        header: Demo Header
        footer: Demo Footer
        style: |
          section { color: red; }
        ---
        <!-- _class: lead -->
        # One

        <!-- 备注：hello -->

        ---
        <!-- backgroundColor: #123456 -->
        <!-- _transition: fade -->
        ## Two

        ---
        <!-- _backgroundColor: #000000 -->
        # Three

        ---
        # Four
        """
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 4)
        XCTAssertEqual(deck.config["theme"]?.value as? String, "gaia")
        XCTAssertEqual(deck.config["slideNumber"]?.value as? String, "c/t")
        XCTAssertNil(deck.config["marp"])
        XCTAssertEqual(deck.slides[0].meta["class"], "lead")
        XCTAssertTrue(deck.slides[0].html.contains("marp-header"))
        XCTAssertTrue(deck.slides[0].html.contains("marp-footer"))
        XCTAssertTrue(deck.slides[0].html.contains("section { color: red; }"))
        XCTAssertTrue(deck.slides[0].notes.contains("备注：hello"))
        XCTAssertEqual(deck.slides[1].meta["data-background-color"], "#123456")
        XCTAssertEqual(deck.slides[1].meta["data-transition"], "fade")
        XCTAssertNil(deck.slides[1].meta["class"])
        XCTAssertEqual(deck.slides[2].meta["data-background-color"], "#000000")
        XCTAssertNil(deck.slides[2].meta["class"])
        XCTAssertEqual(deck.slides[3].meta["data-background-color"], "#123456")
        XCTAssertFalse(deck.slides[3].html.contains("<style>"))
        XCTAssertTrue(deck.slides[1].html.contains("Demo Header"))
    }

    func testMarpHeadingDividerSkipsCodeFence() {
        let md = """
        ---
        headingDivider: 2
        ---
        # Title

        ## A
        body a

        ```python
        ## not a slide
        ```

        ### B
        body b
        """
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 3)
        XCTAssertTrue(deck.slides[0].html.contains("Title"))
        XCTAssertTrue(deck.slides[1].html.contains("A"))
        XCTAssertTrue(deck.slides[2].html.contains("B"))
    }

    func testMarpDirectiveCompletions() {
        let keys = MarkdownEditing.marpDirectiveCompletions(in: "# x\n<!-- _c", caretOffset: 11, transitionIDs: ["fade"])
        XCTAssertNotNil(keys)
        XCTAssertTrue(keys?.candidates.contains("_class: ") == true)
        XCTAssertTrue(keys?.candidates.contains("_color: ") == true)
        let text = "<!-- _transition: fa"
        let vals = MarkdownEditing.marpDirectiveCompletions(in: text, caretOffset: (text as NSString).length, transitionIDs: ["fade", "slide"])
        XCTAssertEqual(vals?.candidates, ["fade"])
        let note = "<!-- 备注：不要补全"
        XCTAssertNil(MarkdownEditing.marpDirectiveCompletions(in: note, caretOffset: (note as NSString).length, transitionIDs: ["fade"]))
        let fm = MarkdownEditing.frontmatterCompletions(in: "---\npaginate: t\n---\n", caretOffset: 15, themeIDs: ["black"], transitionIDs: ["fade"])
        XCTAssertEqual(fm, ["true"])
        let allKeys = MarkdownEditing.frontmatterCompletions(in: "---\n\n---\n", caretOffset: 4, themeIDs: ["black"], transitionIDs: ["fade"]) ?? []
        for legacyKey in ["marp: ", "header: ", "footer: ", "headingDivider: ", "math: ", "style: "] {
            XCTAssertFalse(allKeys.contains(legacyKey), "legacy key leaked: \(legacyKey)")
        }
        XCTAssertTrue(allKeys.contains("theme: "))
        XCTAssertTrue(allKeys.contains("muyan: "))
    }

    func testMarpDiagnostics() {
        let md = """
        ---
        theme: nope
        theme: black
        headingDivider: 9
        ---
        <!-- _colour: red -->
        <!-- _transition: spin -->
        # Hi
        """
        let diags = MarkdownDiagnostics.check(text: md, baseURL: nil)
        let joined = diags.map(\.message).joined(separator: " | ")
        XCTAssertTrue(joined.contains("nope"))
        XCTAssertTrue(joined.contains("theme"))
        XCTAssertTrue(joined.contains("headingDivider"))
        XCTAssertTrue(joined.contains("_colour"))
        XCTAssertTrue(joined.contains("spin"))
    }

    func testMarpWithoutFlagStillRenders() {
        let md = "---\ntheme: gaia\npaginate: true\nheader: H\n---\n<!-- _class: lead -->\n# A\n\n---\n<!-- backgroundColor: #123456 -->\n# B"
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.config["theme"]?.value as? String, "gaia")
        XCTAssertEqual(deck.config["slideNumber"]?.value as? String, "c/t")
        XCTAssertEqual(deck.slides[0].meta["class"], "lead")
        XCTAssertTrue(deck.slides[0].html.contains("H"))
        XCTAssertEqual(deck.slides[1].meta["data-background-color"], "#123456")
    }

    func testMarpBackgroundImageSyntax() {
        let single = MarkdownPipeline.render(text: "![bg](cover.png)\n# Hi")
        XCTAssertEqual(single.slides[0].meta["data-background-image"], "cover.png")
        XCTAssertEqual(single.slides[0].meta["data-background-size"], "cover")
        XCTAssertFalse(single.slides[0].html.contains("![bg"))

        let split = MarkdownPipeline.render(text: "![bg left:40%](a.png)\n# Split")
        XCTAssertTrue(split.slides[0].meta["class"]?.contains("marp-bg-left") == true)
        XCTAssertTrue(split.slides[0].meta["style"]?.contains("--marp-split:40%") == true)
        XCTAssertTrue(split.slides[0].html.contains("marp-bg-pane"))
        XCTAssertTrue(split.slides[0].html.contains("a.png"))

        let multi = MarkdownPipeline.render(text: "![bg](a.png)\n![bg vertical](b.png)\n# Multi")
        XCTAssertTrue(multi.slides[0].meta["class"]?.contains("marp-has-bg") == true)
        XCTAssertTrue(multi.slides[0].meta["class"]?.contains("marp-bg-vertical") == true)
        XCTAssertEqual(multi.slides[0].html.components(separatedBy: "marp-bg-image").count - 1, 2)
    }

    func testMarpScopedStyleIsScoped() {
        let md = "<style scoped>\nh1 { color: red; }\nsection.lead h2 { color: blue; }\n</style>\n# Scoped"
        let deck = MarkdownPipeline.render(text: md)
        let html = deck.slides[0].html
        XCTAssertTrue(deck.slides[0].meta["class"]?.contains("marp-scope-0") == true)
        XCTAssertTrue(html.contains(".reveal section.marp-scope-0 h1"))
        XCTAssertTrue(html.contains(".reveal section.marp-scope-0.lead h2"))
        XCTAssertFalse(html.contains("<style scoped>"))
    }

    func testMarkdownDataPackage() throws {
        let url = URL(fileURLWithPath: "/tmp/demo.md")
        let data = try MuyanDataPackageStore.encode(pdfURL: url, pageCount: 2, notes: ["0": "hello"], inkJSON: "{\"0\":[]}", ocr: [:], kind: "markdown")
        let pkg = try MuyanDataPackageStore.decode(data: data)
        XCTAssertEqual(pkg.kind, "markdown")
        XCTAssertEqual(pkg.sourceFileName, "demo.md")
        XCTAssertEqual(pkg.notes["0"], "hello")
    }

    func testPreflightAltAndNotes() {
        let issues = DeckPreflight.check(text: "# T\n\n![pic](https://example.com/a.png)\n\n<img src=\"https://example.com/b.png\">", fileURL: nil)
        XCTAssertTrue(issues.contains { $0.message.contains("alt") })
        XCTAssertTrue(issues.contains { $0.message.contains("演讲者备注") })
        let good = DeckPreflight.check(text: "# T\n\n![pic](https://example.com/a.png)\n\n<!-- note -->", fileURL: nil)
        XCTAssertFalse(good.contains { $0.message.contains("演讲者备注") })
        let tiny = DeckPreflight.check(text: "# T\n\n<span style=\"font-size: 10px\">tiny</span>\n\n<!-- note -->", fileURL: nil)
        XCTAssertTrue(tiny.contains { $0.message.contains("较小字号") })
    }

    func testSettingsStoreCentral() {
        let oldTW = SettingsStore.typewriter, oldCF = SettingsStore.crossfade
        SettingsStore.typewriter = true
        SettingsStore.crossfade = true
        XCTAssertEqual(UserDefaults.standard.bool(forKey: "muyan.typewriter"), true)
        XCTAssertEqual(UserDefaults.standard.bool(forKey: "muyan.crossfade"), true)
        SettingsStore.typewriter = oldTW
        SettingsStore.crossfade = oldCF
    }

    func testStageStateMatrix() {
        XCTAssertEqual(StageState.resolve(breakActive: false, blackedOut: false, whitedOut: false, frozen: false), .normal)
        XCTAssertEqual(StageState.resolve(breakActive: false, blackedOut: true, whitedOut: false, frozen: false), .black)
        XCTAssertEqual(StageState.resolve(breakActive: false, blackedOut: false, whitedOut: true, frozen: false), .white)
        XCTAssertEqual(StageState.resolve(breakActive: false, blackedOut: false, whitedOut: false, frozen: true), .frozen)
        XCTAssertEqual(StageState.resolve(breakActive: true, blackedOut: true, whitedOut: true, frozen: true), .break)
        XCTAssertEqual(StageState.resolve(breakActive: false, blackedOut: true, whitedOut: true, frozen: true), .black)
        XCTAssertEqual(StageState.resolve(breakActive: false, blackedOut: false, whitedOut: true, frozen: true), .white)
    }

    func testUnifiedSearchEngine() {
        let text = "alpha\nbeta alpha\ngamma"
        let hits = UnifiedSearchEngine.lineHits(in: text, query: "ALPHA")
        XCTAssertEqual(hits.count, 2)
        XCTAssertEqual(hits.first?.line, 1)
        let slides = UnifiedSearchEngine.slideHits(htmls: ["<h1>Alpha</h1>", "<p>beta</p>"], query: "alpha")
        XCTAssertEqual(slides.count, 1)
        XCTAssertEqual(slides.first?.slide, 0)
    }

    func testTransitionValidation() {
        XCTAssertEqual(SlideDirectives.validTransition(" zoom "), "zoom")
        XCTAssertEqual(SlideDirectives.validTransition("bogus"), "")
        let deck = MarkdownPipeline.render(text: "```yaml\ntransition: bogus\nbackgroundTransition: convex\n```\n\n# T")
        XCTAssertNil(deck.slides[0].meta["data-transition"])
        XCTAssertEqual(deck.slides[0].meta["data-background-transition"], "convex")
        let legacy = RevealCatalog.entries.filter { $0.legacy }
        XCTAssertTrue(legacy.contains { $0.id == "marp-bg-split" })
        XCTAssertNil(RevealCatalog.entry(id: "code-lines"))
        XCTAssertNil(RevealCatalog.entry(id: "img-side"))
        XCTAssertTrue(legacy.contains { $0.id == "marp-bg-split" })
        XCTAssertFalse(RevealCatalog.entries.filter { $0.legacy }.contains { $0.id == "layout-cover" })
    }

    func testCatalogIDsUnique() {
        let ids = RevealCatalog.entries.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count)
        XCTAssertNotNil(RevealCatalog.entry(id: "auto-animate"))
    }

    func testSlideDirectivesEquivalence() {
        let block = MarkdownPipeline.render(text: "```yaml\nlayout: two-cols\nbackground: \"#123456\"\ntransition: zoom\nvisibility: uncounted\nautoAnimate: true\nautoAnimateDuration: 0.8\nautoAnimateId: group-a\n```\n\n# T").slides[0]
        XCTAssertTrue(block.meta["class"]?.contains("layout-two-cols") == true)
        XCTAssertEqual(block.meta["data-background-color"], "#123456")
        XCTAssertEqual(block.meta["data-transition"], "zoom")
        XCTAssertEqual(block.meta["data-visibility"], "uncounted")
        XCTAssertNotNil(block.meta["data-auto-animate"])
        XCTAssertEqual(block.meta["data-auto-animate-duration"], "0.8")
        XCTAssertEqual(block.meta["data-auto-animate-id"], "group-a")
        let marp = MarkdownPipeline.render(text: "# T\n\n<!-- _layout: two-cols -->\n<!-- _backgroundColor: \"#123456\" -->\n<!-- _transition: zoom -->").slides[0]
        XCTAssertTrue(marp.meta["class"]?.contains("layout-two-cols") == true)
        XCTAssertEqual(marp.meta["data-background-color"], "#123456")
        XCTAssertEqual(marp.meta["data-transition"], "zoom")
        let reveal = MarkdownPipeline.render(text: "<!-- .slide: class=\"layout-two-cols\", data-background-color=\"#123456\", data-transition=\"zoom\", data-auto-animate, data-auto-animate-duration=\"0.8\" -->\n\n# T").slides[0]
        XCTAssertTrue(reveal.meta["class"]?.contains("layout-two-cols") == true)
        XCTAssertEqual(reveal.meta["data-background-color"], "#123456")
        XCTAssertEqual(reveal.meta["data-transition"], "zoom")
        XCTAssertEqual(reveal.meta["data-auto-animate-duration"], "0.8")
    }

    func testBlockFrontmatterAndGlobalLayers() {
        let md = "---\nglobalTop: \"**ACME**\"\nglobalBottom: \"{{page}} / {{total}}\"\n---\n\n```yaml\nlayout: quote\nclass: lead\nbackground: \"#111827\"\n```\n\n# Title\n\n---\n\n# Second"
        let deck = MarkdownPipeline.render(text: md)
        let first = deck.slides[0]
        XCTAssertTrue(first.meta["class"]?.contains("layout-quote") == true)
        XCTAssertTrue(first.meta["class"]?.contains("lead") == true)
        XCTAssertEqual(first.meta["data-background-color"], "#111827")
        XCTAssertTrue(first.html.contains("muyan-layer-top") && first.html.contains("ACME"))
        XCTAssertTrue(first.html.contains("muyan-layer-bottom") && first.html.contains("1 / 2"))
        XCTAssertTrue(deck.slides[1].html.contains("2 / 2"))
        XCTAssertNotNil(RevealCatalog.entry(id: "block-frontmatter"))
    }

    func testIconShortcodes() {
        let html = MarkdownPipeline.render(text: "状态 :check: 完成，代码 `:check:` 不动，未知 :nope:").slides[0].html
        XCTAssertTrue(html.contains("muyan-icon"))
        XCTAssertTrue(html.contains("<svg"))
        XCTAssertTrue(html.contains(":check:"))
        XCTAssertTrue(html.contains(":nope:"))
        XCTAssertNotNil(RevealCatalog.entry(id: "icon-check"))
        let fenced = MarkdownPipeline.render(text: "```\n:check:\n```").slides[0].html
        XCTAssertFalse(fenced.contains("muyan-icon"))
    }

    func testCodeGroups() {
        let md = "```ts group=api title=main.ts\nlet a = 1\n```\n\n```json group=api title=data.json\n{}\n```"
        let html = MarkdownPipeline.render(text: md).slides[0].html
        XCTAssertTrue(html.contains("muyan-code-tabs"))
        XCTAssertTrue(html.contains("MuyanCodeTabs.select"))
        XCTAssertTrue(html.contains("main.ts") && html.contains("data.json"))
    }

    func testCodeFenceAttributes() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("muyan-code-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("demo.ts")
        try "line1\nline2\nline3\n".write(to: file, atomically: true, encoding: .utf8)
        let base = dir.appendingPathComponent("deck.md")
        let md = "```ts maxHeight=320 lineNumbers src=./demo.ts#L2-L3\n```"
        let html = MarkdownPipeline.render(text: md, baseURL: base).slides[0].html
        XCTAssertTrue(html.contains("data-line-numbers"))
        XCTAssertTrue(html.contains("max-height:320px"))
        XCTAssertTrue(html.contains("line2") && html.contains("line3"))
        XCTAssertFalse(html.contains("line1"))
        let bad = MarkdownPipeline.render(text: "```ts src=../evil.ts\n```", baseURL: base).slides[0].html
        XCTAssertTrue(bad.contains("Refusing") || bad.contains("不允许"))
    }

    func testLayoutAliases() {
        let deck = MarkdownPipeline.render(text: "---\nlayout: cover\n---\n\n# Title\n\n<!-- _layout: two-cols -->\n\n## Two\n\nA\n")
        XCTAssertTrue(deck.slides[0].html.contains("layout-cover") || deck.slides[0].meta.keys.contains("class"))
        let local = MarkdownPipeline.render(text: "# A\n\n<!-- _layout: two-cols -->\n\nBody").slides[0]
        XCTAssertTrue(local.meta["class"]?.contains("layout-two-cols") == true)
        XCTAssertNotNil(RevealCatalog.entry(id: "layout-cover"))
        XCTAssertNotNil(RevealCatalog.entry(id: "layout-two-cols"))
    }

    func testClickNoteMarkersAndStepSnippets() {
        let notes = "intro\n[click] one\n[click:3] three"
        XCTAssertEqual(ClickNoteMarkers.segments(in: notes).map(\.step), [0, 1, 3])
        let ns = notes as NSString
        XCTAssertEqual(ClickNoteMarkers.activeSegment(in: notes, fragmentVisible: 0)?.step, 0)
        XCTAssertEqual(ClickNoteMarkers.activeSegment(in: notes, fragmentVisible: 2)?.step, 1)
        let seg3 = ClickNoteMarkers.activeSegment(in: notes, fragmentVisible: 3)
        XCTAssertEqual(seg3?.step, 3)
        XCTAssertEqual(seg3.map { ns.substring(with: $0.range) }, " three")
        XCTAssertNotNil(RevealCatalog.entry(id: "fragment-step-same"))
        XCTAssertNotNil(RevealCatalog.entry(id: "fragment-step-2"))
    }

    func testSlideRangeParser() {
        XCTAssertEqual(EditorWindowController.parseSlideRange("1,3-5,8", total: 10), [0, 2, 3, 4, 7])
        XCTAssertEqual(EditorWindowController.parseSlideRange(" 2 ， 2-3 ", total: 3), [1, 2])
        XCTAssertNil(EditorWindowController.parseSlideRange("0", total: 5))
        XCTAssertNil(EditorWindowController.parseSlideRange("5-2", total: 5))
    }

    func testSettingsPopupLabelsLocalized() {
        let old = L10n.override
        L10n.override = .zh
        let zhNav = SettingsWindowController.presentationPopupOptions(for: "navigationMode")
        XCTAssertTrue(zhNav.contains(where: { $0.value == "linear" && $0.title.contains("线性") }))
        L10n.override = .en
        let enNav = SettingsWindowController.presentationPopupOptions(for: "navigationMode")
        XCTAssertTrue(enNav.contains(where: { $0.value == "linear" && $0.title.contains("Linear") }))
        XCTAssertFalse(enNav.contains(where: { $0.title.contains("线性") }))
        let enArrow = SettingsWindowController.presentationPopupOptions(for: "arrowMode")
        XCTAssertEqual(enArrow.first(where: { $0.value == "split" })?.title.contains("Split"), true)
        let enSlideNum = SettingsWindowController.presentationPopupOptions(for: "slideNumber")
        XCTAssertEqual(enSlideNum.first(where: { $0.value == "false" })?.title, "Off")
        L10n.override = old
    }

        func testUncountedSlidePageInfo() {
        let deck = MarkdownPipeline.render(text: "# A\n\n---\n\n<!-- .slide: data-visibility=\"uncounted\" -->\n\n## U\n\n---\n\n# C")
        XCTAssertEqual(deck.slides.count, 3)
        XCTAssertTrue(deck.slides[1].isUncounted)
        let p0 = deck.countedPageInfo(for: 0)
        let p1 = deck.countedPageInfo(for: 1)
        let p2 = deck.countedPageInfo(for: 2)
        XCTAssertEqual(p0.current, 1); XCTAssertEqual(p0.total, 2)
        XCTAssertEqual(p1.current, 1); XCTAssertEqual(p1.total, 2)
        XCTAssertEqual(p2.current, 2); XCTAssertEqual(p2.total, 2)
        XCTAssertNotNil(RevealCatalog.entry(id: "visibility-uncounted"))
        XCTAssertNotNil(RevealCatalog.entry(id: "visibility-hidden"))
        XCTAssertNotNil(RevealCatalog.entry(id: "data-state"))
        XCTAssertNotNil(RevealCatalog.entry(id: "config-misc"))
        XCTAssertNotNil(RevealCatalog.entry(id: "config-aspect-4x3"))
        XCTAssertNotNil(RevealCatalog.entry(id: "config-aspect-portrait"))
        XCTAssertNotNil(RevealCatalog.entry(id: "config-arrow-mode"))
        for id in ["auto-animate-id", "auto-animate-restart", "bg-transition-slide", "bg-transition-zoom",
                   "bg-transition-convex", "bg-transition-concave", "bg-transition-none"] {
            XCTAssertNotNil(RevealCatalog.entry(id: id), id)
        }
        let nested = MarkdownPipeline.render(text: "* parent\n  * child1\n  * child2\n* sibling").slides[0].html
        let occurrences = nested.components(separatedBy: "<li class=\"fragment\">").count - 1
        XCTAssertEqual(occurrences, 4)
        XCTAssertTrue(nested.contains("marp-fragment-list"))
        XCTAssertNil(RevealCatalog.entry(id: "vertical-slide"))
        let ar3 = MarkdownPipeline.render(text: "---\nwidth: 1024\nheight: 768\n---\n# A").aspectRatio
        XCTAssertEqual(ar3, 4.0 / 3.0, accuracy: 0.001)
        let arDefault = MarkdownPipeline.render(text: "# A").aspectRatio
        XCTAssertEqual(arDefault, 16.0 / 9.0, accuracy: 0.001)
        XCTAssertTrue(RevealJSBridge.templateHTML().contains("data-visibility=\"hidden\""))
        XCTAssertTrue(RevealJSBridge.templateHTML().contains("showHiddenSlides: true"))
        XCTAssertTrue(RevealJSBridge.templateHTML().contains("layout-full > p > img:only-child"))
        for id in ["auto-animate-duration", "auto-animate-easing", "auto-animate-unmatched",
                   "media-video", "media-video-autoplay", "media-audio", "media-iframe",
                   "config-advanced", "config-parallax"] {
            XCTAssertNotNil(RevealCatalog.entry(id: id), id)
        }
        let md = "---\nnavigationMode: li\n---\n# A"
        let caret = ("---\nnavigationMode: li" as NSString).length
        let cands = MarkdownEditing.frontmatterCompletions(in: md, caretOffset: caret, themeIDs: [], transitionIDs: [])
        XCTAssertTrue(cands?.contains("linear") == true)
        XCTAssertNotNil(RevealCatalog.entry(id: "config-code-theme"))
        XCTAssertTrue(RevealJSBridge.templateHTML().contains("plugin/highlight/"))
        let md2 = "---\nnav\n---\n# A"
        let c2 = MarkdownEditing.frontmatterCompletions(in: md2, caretOffset: ("---\nnav" as NSString).length, themeIDs: [], transitionIDs: [])
        XCTAssertTrue(c2?.contains("navigationMode: ") == true)
    }

    func testAdditionalFragmentCatalog() {
        for id in ["frag-shrink", "frag-fade-in-then-out", "frag-fade-in-then-semi-out",
                   "frag-semi-fade-out", "frag-highlight-blue", "frag-highlight-green",
                   "frag-highlight-current-red", "frag-highlight-current-blue",
                   "frag-highlight-current-green", "frag-current-visible"] {
            XCTAssertNotNil(RevealCatalog.entry(id: id), id)
        }
        XCTAssertFalse(AppModel.shouldInterceptFrameShift(isPDF: false, keyCode: 124))
        XCTAssertTrue(AppModel.shouldInterceptFrameShift(isPDF: true, keyCode: 124))
        XCTAssertTrue(AppModel.shouldInterceptFrameShift(isPDF: true, keyCode: 123))
        XCTAssertFalse(AppModel.shouldInterceptFrameShift(isPDF: false, keyCode: 123))
        for id in ["bg-opacity", "bg-size", "bg-position", "bg-repeat", "bg-video-multi"] {
            XCTAssertNotNil(RevealCatalog.entry(id: id), id)
        }
    }

        func testVerticalSlideSnippet() {
        XCTAssertEqual(MarkdownEditing.verticalSlideBreak(), "\n--\n\n")
        let entry = RevealCatalog.entry(id: "vertical-break")
        XCTAssertNotNil(entry)
        XCTAssertTrue((entry?.snippet ?? "").contains("\n--\n\n"))
        let deck = MarkdownPipeline.render(text: "# A\n\nbody\n--\n\n## Sub\n\nmore")
        XCTAssertEqual(deck.slides.count, 2)
        XCTAssertTrue(deck.slides[1].vertical)
    }

        func testMarpFragmentLists() {
        let md = "* First **bold**\n* Second\n\n1) One\n1) Two\n\n```md\n* Not fragment\n```"
        let deck = MarkdownPipeline.render(text: md)
        let html = deck.slides[0].html
        XCTAssertTrue(html.contains("ul class=\"marp-fragment-list\""))
        XCTAssertTrue(html.contains("ol class=\"marp-fragment-list\""))
        XCTAssertEqual(html.components(separatedBy: "<li class=\"fragment\">").count - 1, 4)
        XCTAssertTrue(html.contains("<strong>bold</strong>"))
        XCTAssertTrue(html.contains("* Not fragment"))
    }

    func testMarpFitHeading() {
        let deck = MarkdownPipeline.render(text: "# <!-- fit --> 一个非常非常长的标题\n## Normal")
        let html = deck.slides[0].html
        XCTAssertTrue(html.contains("<h1 class=\"marp-fit\">一个非常非常长的标题</h1>"))
        XCTAssertFalse(html.contains("<!-- fit -->"))
        XCTAssertTrue(html.contains("<h2") && html.contains("Normal</h2>"))
    }

    func testMarpCompletionCatalogUpdated() {
        let t1 = "<!-- autoScaling: tr"
        let v = MarkdownEditing.marpDirectiveCompletions(in: t1, caretOffset: (t1 as NSString).length, transitionIDs: ["fade"])
        XCTAssertEqual(v?.candidates, ["true"])
        let t2 = "# x\n<!-- auto"
        let k = MarkdownEditing.marpDirectiveCompletions(in: t2, caretOffset: (t2 as NSString).length, transitionIDs: ["fade"])
        XCTAssertTrue(k?.candidates.contains("autoScaling: ") == true)
        let t3 = "# x\n<!-- _auto"
        let k3 = MarkdownEditing.marpDirectiveCompletions(in: t3, caretOffset: (t3 as NSString).length, transitionIDs: ["fade"])
        XCTAssertTrue(k3?.candidates.contains("_autoScaling: ") == true)
        let fm = MarkdownEditing.frontmatterCompletions(in: "---\nauto\n---\n", caretOffset: 8, themeIDs: ["black"], transitionIDs: ["fade"])
        XCTAssertTrue(fm?.contains("autoScaling: ") == true)
        XCTAssertNotNil(RevealCatalog.entry(id: "marp-bg-split"))
        XCTAssertNotNil(RevealCatalog.entry(id: "marp-fragment-ul"))
        XCTAssertNotNil(RevealCatalog.entry(id: "marp-fit-heading"))
        XCTAssertNotNil(RevealCatalog.entry(id: "marp-autoscale"))
        XCTAssertNotNil(RevealCatalog.entry(id: "marp-scoped-style"))
    }

    func testMarpFriendlyLabels() {
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("_autoScaling: ").contains("仅本页自动缩放"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("autoScaling: ").contains("自动缩放"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("true").contains("开启"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("false").contains("关闭"))
        let marpTitles = RevealCatalog.entries.filter { $0.legacy }.map { $0.title }
        XCTAssertFalse(marpTitles.isEmpty)
        for t in marpTitles {
            XCTAssertFalse(t.contains("![bg]"), t)
            XCTAssertFalse(t.contains("_class"), t)
            XCTAssertFalse(t.contains("autoScaling"), t)
            XCTAssertFalse(t.contains("style scoped"), t)
        }
    }

    func testContextualSlash() {
        let themes = ["black", "gaia", "uncover"]
        let trans = ["fade", "slide"]
        func at(_ text: String, after marker: String) -> Int {
            let ns = text as NSString
            let r = ns.range(of: marker)
            XCTAssertNotEqual(r.location, NSNotFound)
            return r.location + r.length
        }
        let t1 = "---\ntheme: /ga\n---\n"
        let c1 = MarkdownEditing.contextualSlash(in: t1, caretOffset: at(t1, after: "/ga"), themeIDs: themes, transitionIDs: trans)
        XCTAssertEqual(c1?.candidates, ["gaia"])
        XCTAssertTrue(c1?.detail.contains("主题") == true)
        let t2 = "---\ntransition: /fa\n---\n"
        let c2 = MarkdownEditing.contextualSlash(in: t2, caretOffset: at(t2, after: "/fa"), themeIDs: themes, transitionIDs: trans)
        XCTAssertEqual(c2?.candidates, ["fade"])
        let t3 = "---\n/\n---\n"
        let c3 = MarkdownEditing.contextualSlash(in: t3, caretOffset: 5, themeIDs: themes, transitionIDs: trans)
        XCTAssertTrue(c3?.candidates.contains("theme: gaia") == true)
        XCTAssertTrue(c3?.candidates.contains("transition: fade") == true)
        XCTAssertTrue(c3?.candidates.contains("autoAnimate: true") == true)
        XCTAssertFalse(c3?.candidates.contains("marp: true") == true)
        XCTAssertFalse(c3?.candidates.contains("headingDivider: 2") == true)
        let t4 = "<!-- _transition: /fa -->"
        let pos4 = at(t4, after: "/fa")
        XCTAssertNil(MarkdownEditing.contextualSlash(in: t4, caretOffset: pos4, themeIDs: themes, transitionIDs: trans))
        let t5 = "<!-- /"
        XCTAssertNil(MarkdownEditing.contextualSlash(in: t5, caretOffset: 6, themeIDs: themes, transitionIDs: trans))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("gaia").contains("暖米"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("uncover").contains("炭黑"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("concave").contains("凹面"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("fade").contains("淡入"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("none").contains("无动画"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("c/t").contains("总页数"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("transition: fade").contains("淡入"))
    }
    func testDirectiveRuntimeFixes() {
        // Default config is actually merged into the JS payload.
        let baseDeck = MarkdownPipeline.render(text: "# A\n\n---\n\n# B")
        let call = RevealJSBridge.loadCall(deck: baseDeck)
        XCTAssertTrue(call.contains("1280") && call.contains("720"), "default canvas should be 1280x720")
        XCTAssertTrue(call.contains("backgroundTransition"))
        // Gradient is rendered as our own layer (Reveal 4.3.1 has no data-background-gradient).
        let grad = MarkdownPipeline.render(text: "<!-- .slide: data-background-gradient=\"linear-gradient(135deg, #000, #fff)\" -->\n\n# G").slides[0]
        XCTAssertNil(grad.meta["data-background-gradient"])
        XCTAssertTrue(grad.meta["class"]?.contains("muyan-has-gradient") == true)
        XCTAssertTrue(grad.html.contains("muyan-bg-gradient"))
        XCTAssertTrue(grad.html.contains("linear-gradient(135deg, #000, #fff)"))
        // Code fence attrs stay attached to the right block after a plain block.
        let fences = """
        ```swift
        let plain = 1
        ```

        ```swift lineNumbers maxHeight=120
        let attr = 2
        ```
        """
        let fdeck = MarkdownPipeline.render(text: fences)
        let fhtml = fdeck.slides[0].html
        let tags = fhtml.components(separatedBy: "<pre")
        XCTAssertGreaterThanOrEqual(tags.count, 3)
        XCTAssertFalse(tags[1].contains("data-line-numbers"))
        XCTAssertTrue(tags[2].contains("data-line-numbers"))
        XCTAssertTrue(tags[2].contains("max-height:120px"))
        // Marp color / local style / paginate.
        let marp = MarkdownPipeline.render(text: "<!-- _color: #ff0000 -->\n<!-- _paginate: skip -->\n<!-- style: \"section { color: red; }\" -->\n\n# T").slides[0]
        XCTAssertTrue(marp.meta["style"]?.contains("color:#ff0000") == true)
        XCTAssertEqual(marp.meta["data-paginate"], "false")
        XCTAssertTrue(marp.html.contains("<style>section { color: red; }</style>"))
        // Multi-background respects per-image fit/contain.
        let bg = MarkdownPipeline.render(text: "![bg](a.jpg)\n![bg fit](b.jpg)\n\n# B").slides[0].html
        XCTAssertTrue(bg.contains("background-size:contain"))
        // Inline notes are kept even when a leading note exists.
        let notes = MarkdownPipeline.render(text: "<!-- leading -->\n\n# T\n\nBody\n\n<!-- [click] inline -->").slides[0].notes
        XCTAssertEqual(notes.count, 2)
        XCTAssertTrue(notes.contains { $0.contains("inline") })
        // Explicit false Auto-Animate attributes are removed.
        let noAnim = MarkdownPipeline.render(text: "<!-- .slide: data-auto-animate=\"false\", data-auto-animate-restart=\"false\" -->\n\n# T").slides[0]
        XCTAssertNil(noAnim.meta["data-auto-animate"])
        XCTAssertNil(noAnim.meta["data-auto-animate-restart"])
        // Vertical sub-slides share the parent's page number.
        let vdeck = MarkdownPipeline.render(text: "# A\n\n--\n\n## Sub\n\n---\n\n# C")
        XCTAssertEqual(vdeck.countedPageInfo(for: 0).current, 1)
        XCTAssertEqual(vdeck.countedPageInfo(for: 0).total, 2)
        XCTAssertEqual(vdeck.countedPageInfo(for: 1).current, 1)
        XCTAssertEqual(vdeck.countedPageInfo(for: 1).total, 2)
        XCTAssertEqual(vdeck.countedPageInfo(for: 2).current, 2)
        XCTAssertEqual(EditorWindowController.aspectLabel(4.0 / 3.0), "4:3")
        XCTAssertEqual(EditorWindowController.aspectLabel(9.0 / 16.0), "9:16")
        // Additional Slidev layouts + magic line highlight + background URL / hide.
        for id in ["layout-big-points", "layout-two-cols-header", "layout-iframe", "layout-iframe-left", "layout-iframe-right"] {
            XCTAssertNotNil(RevealCatalog.entry(id: id), id)
        }
        let big = MarkdownPipeline.render(text: "<!-- _layout: two-cols-header -->\n\n# Head\n\nBody").slides[0]
        XCTAssertTrue(big.meta["class"]?.contains("layout-two-cols-header") == true)
        let magic = MarkdownPipeline.render(text: "```ts {1-2|3}\nconst a = 1\n```").slides[0].html
        XCTAssertTrue(magic.contains("data-line-numbers=\"1-2|3\""))
        let bgUrl = MarkdownPipeline.render(text: "```yaml\nbackground: /images/bg.jpg\nhide: true\n```\n\n# H").slides[0]
        XCTAssertEqual(bgUrl.meta["data-background-image"], "/images/bg.jpg")
        XCTAssertNil(bgUrl.meta["data-background-color"])
        XCTAssertEqual(bgUrl.meta["data-visibility"], "hidden")
        // Notes inside fenced code are ignored; header/footer offset classes exist.
        let noteFence = "<!-- lead -->\n\n```md\n<!-- not a note -->\n```\n\n<!-- real inline -->"
        let nf = MarkdownPipeline.render(text: noteFence).slides[0].notes
        XCTAssertEqual(nf, ["lead", "real inline"])
        let hf = MarkdownPipeline.render(text: "---\nheader: H\nfooter: F\n---\n\n# A")
        XCTAssertTrue(hf.slides[0].html.contains("marp-header"))
        XCTAssertTrue(hf.slides[0].html.contains("marp-footer"))
        XCTAssertTrue(RevealJSBridge.templateHTML().contains(":has(> .marp-header) .muyan-layer-top"))
    }

    func testMuyanSyntaxV1() throws {
        let md = """
        ---
        muyan:
          version: 1
          theme: gaia
          size: "4:3"
          transition: zoom
          backgroundTransition: convex
          slideNumber: c/t
          autoScaling: true
          arrowMode: split
          codeTheme: zenburn
          marpListFragments: off
          globalLayers:
            top: "TOP"
            bottom: "{{page}} / {{total}}"
          defaults:
            transition: fade
          advanced:
            progress: false
        ---

        # A

        ---

        ```muyan
        layout: image-right
        class:
          - lead
          - invert
        background:
          image: ./bg.jpg
          gradient: "linear-gradient(135deg, #000, #fff)"
          size: contain
          opacity: 0.8
        color: "#ff0000"
        transition: slide
        visibility: uncounted
        paginate: skip
        autoScaling: false
        list: steps
        autoAnimate:
          enabled: true
          duration: 0.8
          unmatched: false
          id: group-a
          restart: false
        layers:
          top: "SLIDE-TOP"
          bottom: "SLIDE-BOTTOM"
        notes: |
          muyan note
        ```

        # T

        * one
        * two
        """
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 2)
        let json = String(decoding: try JSONEncoder().encode(deck), as: UTF8.self)
        XCTAssertTrue(json.contains("\"theme\":\"gaia\"") || json.contains("gaia"))
        XCTAssertTrue(json.contains("1024") && json.contains("768"), json)
        XCTAssertTrue(json.contains("split"))
        XCTAssertTrue(json.contains("zenburn"))
        XCTAssertTrue(json.contains("progress"))
        let s = deck.slides[1]
        XCTAssertTrue(s.meta["class"]?.contains("layout-image-right") == true)
        XCTAssertTrue(s.meta["class"]?.contains("lead") == true)
        XCTAssertTrue(s.meta["class"]?.contains("invert") == true)
        XCTAssertEqual(s.meta["data-background-image"], "./bg.jpg")
        XCTAssertNil(s.meta["data-background-gradient"])
        XCTAssertTrue(s.html.contains("muyan-bg-gradient") && s.html.contains("linear-gradient"), s.html)
        XCTAssertEqual(s.meta["data-background-size"], "contain")
        XCTAssertEqual(s.meta["data-background-opacity"], "0.8")
        XCTAssertTrue(s.meta["style"]?.contains("color:#ff0000") == true)
        XCTAssertEqual(s.meta["data-transition"], "slide")
        XCTAssertEqual(s.meta["data-visibility"], "uncounted")
        XCTAssertEqual(s.meta["data-paginate"], "false")
        XCTAssertEqual(s.meta["data-auto-scaling"], "false")
        XCTAssertNotNil(s.meta["data-auto-animate"])
        XCTAssertEqual(s.meta["data-auto-animate-duration"], "0.8")
        XCTAssertEqual(s.meta["data-auto-animate-id"], "group-a")
        XCTAssertEqual(s.meta["data-auto-animate-unmatched"], "false")
        XCTAssertNil(s.meta["data-auto-animate-restart"])
        XCTAssertTrue(s.html.contains("SLIDE-TOP") && s.html.contains("SLIDE-BOTTOM"))
        XCTAssertTrue(s.notes.contains("muyan note"))
        XCTAssertTrue(s.html.contains("<li class=\"fragment"))
        XCTAssertTrue(deck.diagnostics.contains { $0.severity == .warning && $0.key == "background" })
        // Global layers are applied to first slide too.
        XCTAssertTrue(deck.slides[0].html.contains("TOP"), deck.slides[0].html)
        XCTAssertTrue(deck.slides[0].html.contains("1 / 1"), deck.slides[0].html)

        // In a muyan page, * lists are normal unless list: steps.
        let normal = MarkdownPipeline.render(text: "```muyan\nlayout: center\n```\n\n* a\n* b")
        XCTAssertFalse(normal.slides[0].html.contains("<li class=\"fragment"))
        // Legacy deck without muyan keeps the old auto fragment behavior.
        let legacy = MarkdownPipeline.render(text: "* a\n* b")
        XCTAssertTrue(legacy.slides[0].html.contains("<li class=\"fragment"))

        // Precedence: slide muyan > block yaml > .slide > defaults.
        let prec = MarkdownPipeline.render(text: """
        ---
        muyan:
          version: 1
          defaults:
            transition: fade
        ---
        <!-- .slide: class="rev", data-transition="zoom" -->
        ```muyan
        transition: slide
        class: my
        ```
        ```yaml
        transition: convex
        class: blk
        ```
        # T
        """)
        let p = prec.slides[0]
        XCTAssertEqual(p.meta["data-transition"], "slide")
        for c in ["rev", "blk", "my"] { XCTAssertTrue(p.meta["class"]?.contains(c) == true, c) }

        // Defaults are used when the slide has no override.
        let dflt = MarkdownPipeline.render(text: "---\nmuyan:\n  version: 1\n  defaults:\n    transition: fade\n---\n# A")
        XCTAssertEqual(dflt.slides[0].meta["data-transition"], "fade")

        // Strict validation diagnostics for bad muyan keys/values.
        let bad = MarkdownPipeline.render(text: "---\nmuyan:\n  version: 2\n  bogus: 1\n---\n\n```muyan\nbogus: 1\ntransition: bogus\nvisibility: maybe\n```\n\n# B")
        XCTAssertTrue(bad.diagnostics.contains { $0.severity == .error && $0.key == "version" })
        XCTAssertTrue(bad.diagnostics.contains { $0.severity == .error && $0.key == "bogus" && $0.source == .muyan })
        XCTAssertTrue(bad.diagnostics.contains { $0.severity == .error && $0.key == "transition" })
        // Registry is the single source for keys/enums/layout values.
        XCTAssertEqual(Set(DirectiveRegistry.deckKeys), MuyanDirectiveParser.deckKeys)
        XCTAssertEqual(Set(DirectiveRegistry.slideKeys), MuyanDirectiveParser.slideKeys)
        XCTAssertEqual(DirectiveRegistry.allowedValues("transition", scope: .slide), ["none", "fade", "slide", "zoom", "convex", "concave"])
        XCTAssertTrue(DirectiveRegistry.layoutValues.contains("iframe-right"))
        XCTAssertEqual(DirectiveRegistry.def("class", scope: .slide)?.id, "class")
        let badLayout = MarkdownPipeline.render(text: "```muyan\nlayout: not-a-layout\n```\n\n# X")
        XCTAssertTrue(badLayout.diagnostics.contains { $0.severity == .error && $0.key == "layout" })
        let issues = DeckPreflight.check(text: "```muyan\nlayout: not-a-layout\n```\n\n# X", fileURL: nil)
        XCTAssertTrue(issues.contains { $0.severity == .error && $0.message.contains("layout") })
        // Deck defaults.list applies when the slide has no explicit list mode.
        let dSteps = MarkdownPipeline.render(text: "---\nmuyan:\n  version: 1\n  defaults:\n    list: steps\n---\n\n* a\n* b")
        XCTAssertTrue(dSteps.slides[0].html.contains("<li class=\"fragment"))
        let dNormal = MarkdownPipeline.render(text: "---\nmuyan:\n  version: 1\n  defaults:\n    list: normal\n---\n\n* a\n* b")
        XCTAssertFalse(dNormal.slides[0].html.contains("<li class=\"fragment"))
    }

    func testMuyanHalfEditedYAMLFallsBackToLastValid() {
        MuyanDirectiveParser.clearSlideCache()
        let url = URL(fileURLWithPath: "/tmp/muyan_fallback_\(UUID().uuidString).md")
        let valid = "```muyan\nlayout: center\ntransition: zoom\nlist: steps\n```\n\n# A\n\n* a"
        let d1 = MarkdownPipeline.render(text: valid, baseURL: url)
        XCTAssertTrue(d1.slides[0].meta["class"]?.contains("layout-center") == true)
        XCTAssertEqual(d1.slides[0].meta["data-transition"], "zoom")
        XCTAssertTrue(d1.slides[0].html.contains("<li class=\"fragment"))
        let broken = "```muyan\nlayout: center\ntransition: [\n```\n\n# A\n\n* a"
        let d2 = MarkdownPipeline.render(text: broken, baseURL: url)
        // Invalid YAML keeps last valid directives instead of dropping them.
        XCTAssertTrue(d2.slides[0].meta["class"]?.contains("layout-center") == true)
        XCTAssertEqual(d2.slides[0].meta["data-transition"], "zoom")
        XCTAssertTrue(d2.slides[0].html.contains("<li class=\"fragment"))
        XCTAssertTrue(d2.diagnostics.contains { $0.severity == .error && $0.key == "muyan" })
        XCTAssertTrue(d2.diagnostics.contains { $0.severity == .info && $0.key == "muyan" })
        MuyanDirectiveParser.clearSlideCache()
    }

    func testMuyanCompletions() {
        func complete(_ text: String) -> [String]? {
            MarkdownEditing.muyanCompletions(in: text, caretOffset: (text as NSString).length)
        }
        let k = complete("```muyan\nlay")
        XCTAssertTrue(k?.contains("layout: ") == true)
        XCTAssertTrue(k?.contains("layers: ") == true)
        let v = complete("```muyan\nlayout: ")
        XCTAssertTrue(v?.contains("cover") == true && v?.contains("two-cols") == true)
        let nested = complete("```muyan\nbackground:\n  im")
        XCTAssertEqual(nested, ["image: "])
        let nestedVal = complete("```muyan\nbackground:\n  transition: ")
        XCTAssertTrue(nestedVal?.contains("zoom") == true)
        let aa = complete("```muyan\nautoAnimate:\n  dur")
        XCTAssertEqual(aa, ["duration: "])
        XCTAssertNil(complete("# outside\nlay"))
    }

    func testLegacyDialectCompatAfterMuyan() {
        let md = """
        ---
        theme: black
        transition: fade
        ---
        <!-- .slide: data-transition="zoom", class="rev" -->
        <!-- _backgroundColor: #112233 -->
        # A
        """
        let d = MarkdownPipeline.render(text: md)
        XCTAssertEqual(d.slides[0].meta["data-transition"], "zoom")
        XCTAssertEqual(d.slides[0].meta["data-background-color"], "#112233")
        XCTAssertTrue(d.slides[0].meta["class"]?.contains("rev") == true)
        XCTAssertTrue(d.diagnostics.isEmpty)
        let mixed = """
        ---
        muyan:
          version: 1
          defaults:
            transition: slide
        ---
        <!-- .slide: data-transition="zoom" -->
        <!-- _backgroundColor: #112233 -->
        ```muyan
        transition: convex
        ```
        # A
        """
        let m = MarkdownPipeline.render(text: mixed)
        XCTAssertEqual(m.slides[0].meta["data-transition"], "convex")
        XCTAssertEqual(m.slides[0].meta["data-background-color"], "#112233")
        let ptrue = MarkdownPipeline.render(text: "```muyan\npaginate: true\n```\n# P")
        XCTAssertEqual(ptrue.slides[0].meta["data-paginate"], "true")
        // Canonical media background attrs remove redundant legacy data-background.
        let bg = MarkdownPipeline.render(text: "<!-- .slide: data-background=\"./bg.jpg\" -->\n# B")
        XCTAssertNil(bg.slides[0].meta["data-background"])
        XCTAssertEqual(bg.slides[0].meta["data-background-image"], "./bg.jpg")
        let gr = MarkdownPipeline.render(text: "<!-- .slide: data-background=\"#111\", data-background-image=\"./bg.jpg\" -->\n# G")
        XCTAssertNil(gr.slides[0].meta["data-background"])
        XCTAssertEqual(gr.slides[0].meta["data-background-color"], "#111")
    }

    func testScopedStyleAtRules() {
        let md = """
        <style scoped>
        @media (max-width: 600px) {
          h1 { font-size: 20px; }
        }
        @keyframes fadeIn { from { opacity: 0; } to { opacity: 1; } }
        h2 { color: red; }
        </style>
        # T
        """
        let d = MarkdownPipeline.render(text: md)
        let html = d.slides[0].html
        XCTAssertTrue(html.contains(".reveal section.marp-scope-0 h1"), html)
        XCTAssertTrue(html.contains("from { opacity: 0; }"), html)
        XCTAssertFalse(html.contains(".reveal section.marp-scope-0 from"), html)
        XCTAssertTrue(html.contains(".reveal section.marp-scope-0 h2"), html)
    }

    func testMuyanFrontmatterCompletions() {
        func completeFrontmatter(_ prefix: String) -> [String]? {
            let text = prefix + "\n---\n"
            return MarkdownEditing.frontmatterCompletions(in: text, caretOffset: (prefix as NSString).length,
                                                          themeIDs: ["black", "league"], transitionIDs: ["fade", "slide"])
        }
        let k = completeFrontmatter("---\nmuyan:\n  ver")
        XCTAssertTrue(k?.contains("  version: ") == true)
        let size = completeFrontmatter("---\nmuyan:\n  size: ")
        XCTAssertTrue(size?.contains("16:9") == true)
        let trans = completeFrontmatter("---\nmuyan:\n  transition: ")
        XCTAssertTrue(trans?.contains("zoom") == true)
        let theme = completeFrontmatter("---\nmuyan:\n  theme: ")
        XCTAssertTrue(theme?.contains("league") == true)
        let top = completeFrontmatter("---\nmuy")
        XCTAssertTrue(top?.contains("muyan: ") == true)
    }

    func testMuyanKitTemplate() {
        guard let tpl = DeckTemplates.all.first(where: { $0.id == "muyan-kit" }) else {
            XCTFail("muyan-kit template missing"); return
        }
        let md = tpl.build("league", "slide")
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertEqual(deck.slides.count, 4)
        XCTAssertTrue(deck.slides[0].meta["class"]?.contains("layout-cover") == true)
        // First slide follows the chosen theme; only the dedicated background
        // demo slide overrides it with a gradient.
        XCTAssertFalse(deck.slides[0].html.contains("muyan-bg-gradient"))
        XCTAssertTrue(deck.slides[0].notes.joined().contains("开场白"))
        XCTAssertTrue(deck.slides[1].html.contains("<li class=\"fragment"))
        XCTAssertTrue(deck.slides[2].html.contains("muyan-bg-gradient"))
        XCTAssertTrue(deck.slides[2].meta["class"]?.contains("layout-center") == true)
        XCTAssertEqual(deck.slides[2].meta["data-visibility"], "uncounted")
        XCTAssertEqual(deck.slides[3].meta["data-paginate"], "false")
        XCTAssertFalse(deck.diagnostics.contains { $0.severity == .error })
    }

    func testMuyanRevealDeckParityAndAdvancedValidation() {
        let md = """
        ---
        muyan:
          version: 1
          width: 1024
          height: 768
          margin: 0.12
          minScale: 0.2
          maxScale: 2
          viewDistance: 4
          mobileViewDistance: 2
          autoPlayMedia: true
          preloadIframes: false
          parallaxBackgroundImage: "assets/bg.jpg"
          parallaxBackgroundSize: "cover"
          parallaxBackgroundRepeat: "no-repeat"
          parallaxBackgroundPosition: "center"
          parallaxBackgroundHorizontal: 100
          parallaxBackgroundVertical: -50
          pdfMaxPagesPerSlide: 1
          pdfSeparateFragments: false
          pdfPageHeightOffset: -1
        ---
        # A
        """
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertFalse(deck.diagnostics.contains { $0.severity == .error })
        XCTAssertFalse(deck.diagnostics.contains { $0.severity == .warning })
        XCTAssertEqual((deck.config["width"]?.value as? NSNumber)?.intValue, 1024)
        XCTAssertEqual((deck.config["height"]?.value as? NSNumber)?.intValue, 768)
        XCTAssertEqual((deck.config["margin"]?.value as? Double) ?? -1, 0.12, accuracy: 0.0001)
        XCTAssertEqual((deck.config["minScale"]?.value as? Double) ?? -1, 0.2, accuracy: 0.0001)
        XCTAssertEqual((deck.config["maxScale"]?.value as? Double) ?? -1, 2, accuracy: 0.0001)
        XCTAssertEqual(deck.config["autoPlayMedia"]?.value as? Bool, true)
        XCTAssertEqual(deck.config["preloadIframes"]?.value as? Bool, false)
        XCTAssertEqual(deck.config["parallaxBackgroundImage"]?.value as? String, "assets/bg.jpg")
        XCTAssertEqual((deck.config["parallaxBackgroundHorizontal"]?.value as? Double) ?? -999, 100, accuracy: 0.001)
        XCTAssertEqual((deck.config["parallaxBackgroundVertical"]?.value as? Double) ?? 999, -50, accuracy: 0.001)
        XCTAssertEqual((deck.config["pdfMaxPagesPerSlide"]?.value as? NSNumber)?.intValue, 1)
        XCTAssertEqual(deck.config["pdfSeparateFragments"]?.value as? Bool, false)
        XCTAssertEqual((deck.config["pdfPageHeightOffset"]?.value as? NSNumber)?.intValue, -1)
        XCTAssertEqual((deck.config["viewDistance"]?.value as? NSNumber)?.intValue, 4)

        // Advanced raw Reveal config passes through when valid.
        let goodAdv = MarkdownPipeline.render(text: "---\nmuyan:\n  version: 1\n  advanced:\n    margin: 0.15\n    minScale: 0.3\n---\n# A")
        XCTAssertFalse(goodAdv.diagnostics.contains { $0.severity != .info })
        XCTAssertEqual((goodAdv.config["margin"]?.value as? Double) ?? -1, 0.15, accuracy: 0.0001)
        XCTAssertEqual((goodAdv.config["minScale"]?.value as? Double) ?? -1, 0.3, accuracy: 0.0001)

        // Unknown keys, wrong types, JS-only options and explicit conflicts warn.
        let bad = MarkdownPipeline.render(text: "---\nmuyan:\n  version: 1\n  margin: 0.1\n  advanced:\n    bogusKey: 1\n    margin: 0.2\n    center: maybe\n    autoAnimateMatcher: foo\n---\n# A")
        let warnings = bad.diagnostics.filter { $0.severity == .warning }
        XCTAssertTrue(warnings.contains { $0.key == "advanced.bogusKey" })
        XCTAssertTrue(warnings.contains { $0.key == "advanced.margin" })
        XCTAssertTrue(warnings.contains { $0.key == "advanced.center" })
        XCTAssertTrue(warnings.contains { $0.key == "advanced.autoAnimateMatcher" })

        // Every Reveal 4.3.1 default key must be accepted by advanced validation
        // (no "unknown config key" warning).
        let revealKeys = ["width", "height", "margin", "minScale", "maxScale", "controls", "controlsTutorial", "controlsLayout", "controlsBackArrows", "progress", "slideNumber", "showSlideNumber", "hashOneBasedIndex", "hash", "respondToHashChanges", "history", "keyboard", "keyboardCondition", "disableLayout", "overview", "center", "touch", "loop", "rtl", "navigationMode", "shuffle", "fragments", "fragmentInURL", "embedded", "help", "pause", "showNotes", "showHiddenSlides", "autoPlayMedia", "preloadIframes", "autoAnimate", "autoAnimateMatcher", "autoAnimateEasing", "autoAnimateDuration", "autoAnimateUnmatched", "autoAnimateStyles", "autoSlide", "autoSlideStoppable", "autoSlideMethod", "defaultTiming", "mouseWheel", "previewLinks", "postMessage", "postMessageEvents", "focusBodyOnPageVisibilityChange", "transition", "transitionSpeed", "backgroundTransition", "parallaxBackgroundImage", "parallaxBackgroundSize", "parallaxBackgroundRepeat", "parallaxBackgroundPosition", "parallaxBackgroundHorizontal", "parallaxBackgroundVertical", "pdfMaxPagesPerSlide", "pdfSeparateFragments", "pdfPageHeightOffset", "viewDistance", "mobileViewDistance", "display", "hideInactiveCursor", "hideCursorTime", "dependencies", "plugins"]
        let valueFor: (String) -> String = { key in
            switch key {
            case "slideNumber": return "\"c/t\""
            case "width", "height", "autoSlide", "pdfMaxPagesPerSlide", "pdfPageHeightOffset", "viewDistance", "mobileViewDistance": return "1"
            case "margin", "minScale", "maxScale", "autoAnimateDuration", "defaultTiming", "parallaxBackgroundHorizontal", "parallaxBackgroundVertical", "hideCursorTime": return "0.1"
            case "transition", "backgroundTransition": return "fade"
            case "transitionSpeed": return "default"
            case "showSlideNumber": return "all"
            case "navigationMode": return "default"
            case "controlsLayout": return "bottom-right"
            case "controlsBackArrows": return "faded"
            case "autoAnimateEasing": return "ease"
            case "display": return "block"
            case "parallaxBackgroundImage", "parallaxBackgroundSize", "parallaxBackgroundRepeat", "parallaxBackgroundPosition": return "x"
            case "autoAnimateStyles", "plugins", "dependencies": return "[]"
            case "keyboard", "keyboardCondition", "katex": return "{}"
            default: return "true"
            }
        }
        let advancedYAML = revealKeys.map { "    \($0): \(valueFor($0))" }.joined(separator: "\n")
        let allKeys = MarkdownPipeline.render(text: "---\nmuyan:\n  version: 1\n  advanced:\n\(advancedYAML)\n---\n# A")
        let unknownWarnings = allKeys.diagnostics.filter { $0.severity == .warning && $0.key.hasPrefix("advanced.") && $0.message.contains("未知") }
        XCTAssertTrue(unknownWarnings.isEmpty, "unexpected unknown Reveal keys: \(unknownWarnings.map(\.key))")

        // Mixed top-level and muyan frontmatter warns and lets muyan win.
        let mixed = MarkdownPipeline.render(text: "---\ntheme: beige\nmuyan:\n  version: 1\n  theme: moon\n---\n# A")
        XCTAssertTrue(mixed.diagnostics.contains { $0.severity == .warning && $0.key == "theme" })
        XCTAssertEqual(mixed.config["theme"]?.value as? String, "moon")
    }

    func testLayoutRecipesAndSkeletonAnalysis() {
        XCTAssertEqual(Set(SlideLayoutRecipes.all.map(\.id)), Set(DirectiveRegistry.layoutValues))
        XCTAssertEqual(SlideLayoutRecipes.common.count, 10)
        for r in SlideLayoutRecipes.all {
            let sk = r.skeleton(zh: true, existingTitle: nil)
            XCTAssertFalse(sk.isEmpty, r.id)
            XCTAssertTrue(r.descZh.count > 0 && r.descEn.count > 0, r.id)
        }
        // Two-column recipes must render an actual grid wrapper.
        let two = SlideLayoutRecipes.recipe(for: "two-cols")!
        let sk = two.skeleton(zh: true, existingTitle: "对比")
        XCTAssertTrue(sk.contains("::: col"))
        let md = "```muyan\nlayout: two-cols\n```\n\n" + sk
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertTrue(deck.slides[0].html.contains("muyan-cols"))
        XCTAssertTrue(deck.slides[0].html.contains("muyan-col"))
        XCTAssertTrue(deck.slides[0].html.contains("repeat(2, minmax(0, 1fr))"))
        XCTAssertTrue(deck.slides[0].html.contains("对比"))
        XCTAssertTrue(deck.slides[0].html.contains("<strong>左栏</strong>"))
        XCTAssertTrue(deck.slides[0].html.contains("要点一"))
        // Three columns + code fences inside a column stay intact.
        let three = """
        ::: col
        ```swift
        let x = 1
        ```
        :::

        ::: col
        - B
        :::

        ::: col
        - C
        :::
        """
        let d3 = MarkdownPipeline.render(text: three)
        XCTAssertTrue(d3.slides[0].html.contains("repeat(3, minmax(0, 1fr))"))
        XCTAssertTrue(d3.slides[0].html.contains("language-swift"))

        // Fresh placeholder heading is safe to replace; a filled page is not.
        let fresh = SlideLayoutRecipes.analyzeSlideSource("```muyan\nlayout: cover\n```\n\n## 新的一页")
        XCTAssertTrue(fresh.canReplaceBody)
        XCTAssertEqual(fresh.title, "新的一页")
        XCTAssertTrue(fresh.prefix.contains("layout: cover"))
        let filled = SlideLayoutRecipes.analyzeSlideSource("## 标题\n\n正文内容")
        XCTAssertFalse(filled.canReplaceBody)
        XCTAssertNil(filled.title)
        let cover = SlideLayoutRecipes.recipe(for: "cover")!
        XCTAssertTrue(cover.skeleton(zh: true, existingTitle: "新的一页").contains("# 新的一页"))
    }

    func testSlideComposerParseSerialize() {
        for id in DirectiveRegistry.layoutValues {
            XCTAssertFalse(SlideComposer.fields(for: id).isEmpty, id)
        }
        // Two-column round trip
        let two = SlideLayoutRecipes.recipe(for: "two-cols")!
        let src = "```muyan\nlayout: two-cols\n```\n\n" + two.skeleton(zh: true, existingTitle: "对比")
        let doc = SlideComposer.parse(source: src, recipeID: "two-cols")
        XCTAssertEqual(doc.text("title"), "对比")
        XCTAssertEqual(doc.text("leftTitle"), "左栏")
        XCTAssertEqual(doc.bullets("leftBullets"), ["要点一", "要点二"])
        XCTAssertEqual(doc.text("rightTitle"), "右栏")
        XCTAssertEqual(doc.bullets("rightBullets"), ["要点一", "要点二"])
        var edited = doc
        edited.values["leftBullets"] = .bullets(["成本低", "上手快"])
        edited.values["rightBullets"] = .bullets(["扩展性强", "需要培训"])
        let out = SlideComposer.serialize(edited)
        XCTAssertTrue(out.contains("layout: two-cols"))
        XCTAssertTrue(out.contains("::: col"))
        XCTAssertTrue(out.contains("- 成本低"))
        XCTAssertTrue(out.contains("- 扩展性强"))
        let again = SlideComposer.parse(source: out, recipeID: "two-cols")
        XCTAssertEqual(again.bullets("leftBullets"), ["成本低", "上手快"])
        XCTAssertEqual(again.bullets("rightBullets"), ["扩展性强", "需要培训"])

        // Unrecognized content is preserved in extra instead of being dropped.
        let messy = "```muyan\nlayout: default\n```\n\n## 标题\n\n- a\n\n额外段落\n\n```swift\nlet x = 1\n```"
        let d = SlideComposer.parse(source: messy, recipeID: "default")
        XCTAssertEqual(d.text("title"), "标题")
        XCTAssertEqual(d.bullets("bullets"), ["a"])
        XCTAssertTrue(d.extra.contains("额外段落"))
        XCTAssertTrue(d.extra.contains("let x = 1"))
        let preserved = SlideComposer.serialize(d)
        XCTAssertTrue(preserved.contains("额外段落"))
        XCTAssertTrue(preserved.contains("let x = 1"))

        // Quote and image fields
        let q = SlideComposer.parse(source: "> 一句话\n>\n> —— 某人", recipeID: "quote")
        XCTAssertEqual(q.text("quote"), "一句话")
        XCTAssertEqual(q.text("source"), "某人")
        let img = SlideComposer.parse(source: "## 标题\n\n- 要点\n\n![图注](assets/a.png)", recipeID: "image-right")
        XCTAssertEqual(img.text("imagePath"), "assets/a.png")
        XCTAssertEqual(img.text("imageCaption"), "图注")
    }

    func testSlideComposerMigration() {
        let source = "## 方案对比\n\n- 成本低\n- 上手快\n- 扩展强\n- 需要培训"
        let migrated = SlideComposer.migrate(source: source, from: "default", to: "two-cols",
                                             newPrefix: "```muyan\nlayout: two-cols\n```")
        XCTAssertEqual(migrated.text("title"), "方案对比")
        XCTAssertEqual(migrated.bullets("leftBullets"), ["成本低", "上手快"])
        XCTAssertEqual(migrated.bullets("rightBullets"), ["扩展强", "需要培训"])
        XCTAssertEqual(migrated.extra, "")
        let out = SlideComposer.serialize(migrated)
        XCTAssertTrue(out.contains("layout: two-cols"))
        XCTAssertTrue(out.contains("::: col"))
        XCTAssertTrue(out.contains("成本低"))
        XCTAssertTrue(out.contains("需要培训"))
        // A flow with no layout selected still opens the Arrange panel path:
        // every layout recipe has fields and serialize is lossless for empty docs.
        for id in ["default", "two-cols-header", "quote", "image-left", "fact", "iframe-right"] {
            let d = SlideComposer.parse(source: "## T\n\n- one\n- two", recipeID: id)
            XCTAssertFalse(SlideComposer.serialize(d).isEmpty, id)
        }
    }

    func testAllLayoutsComposerAndMigration() {
        // Every layout's own skeleton maps to non-empty form fields and round-trips.
        for r in SlideLayoutRecipes.all {
            let sk = r.skeleton(zh: true, existingTitle: "示例标题")
            let prefix = r.id == "default" ? "" : "```muyan\nlayout: \(r.id)\n```\n\n"
            let doc = SlideComposer.parse(source: prefix + sk, recipeID: r.id)
            let hasValue = doc.values.values.contains { v in
                switch v {
                case .text(let t): return !t.trimmingCharacters(in: .whitespaces).isEmpty
                case .bullets(let a): return !a.isEmpty
                }
            }
            XCTAssertTrue(hasValue, "empty composer fields for \(r.id)")
            XCTAssertFalse(SlideComposer.serialize(doc).isEmpty, r.id)
        }

        // Switching to every layout migrates a generic content page without
        // dropping its title, bullets, image or paragraph.
        let source = "## 标题\n\n- 一\n- 二\n- 三\n\n![图](assets/a.png)\n\n补充段落"
        for id in DirectiveRegistry.layoutValues {
            let prefix = id == "default" ? "" : "```muyan\nlayout: \(id)\n```"
            let migrated = SlideComposer.migrate(source: source, from: "default", to: id, newPrefix: prefix)
            let out = SlideComposer.serialize(migrated)
            XCTAssertTrue(out.contains("标题"), "title lost for \(id): \(out)")
            XCTAssertTrue(out.contains("一"), "bullet lost for \(id): \(out)")
            XCTAssertTrue(out.contains("补充段落"), "paragraph lost for \(id): \(out)")
            XCTAssertTrue(out.contains("assets/a.png"), "image lost for \(id): \(out)")
        }
    }

    func testDeckAutoAnimateAndOriginLabels() {
        let md = """
        ---
        muyan:
          version: 1
          autoAnimate: true
          autoAnimateEasing: ease-out
          autoAnimateDuration: 0.6
          autoAnimateUnmatched: false
          autoAnimateStyles:
            - opacity
            - transform
        ---
        # A
        """
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertFalse(deck.diagnostics.contains { $0.severity == .error || $0.severity == .warning })
        XCTAssertEqual(deck.config["autoAnimate"]?.value as? Bool, true)
        XCTAssertEqual(deck.config["autoAnimateEasing"]?.value as? String, "ease-out")
        XCTAssertEqual((deck.config["autoAnimateDuration"]?.value as? Double) ?? -1, 0.6, accuracy: 0.0001)
        XCTAssertEqual(deck.config["autoAnimateUnmatched"]?.value as? Bool, false)
        let styles = deck.config["autoAnimateStyles"]?.value as? [Any]
        XCTAssertEqual(styles?.count, 2)
        XCTAssertEqual(styles?.first as? String, "opacity")

        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("arrowMode: ").contains("幕演扩展"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("margin: ").contains("Reveal 原生"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("autoAnimateDuration: ").contains("Reveal 原生"))
        let savedLang = L10n.override
        L10n.override = .zh
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("autoAnimate: true").contains("自动动画"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("arrowMode: split").contains("分离"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("codeTheme: zenburn").contains("代码高亮"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("ease-out").contains("缓出"))
        L10n.override = .en
        let enDuration = MarkdownEditing.friendlyCompletionTitle("autoAnimateDuration: ")
        XCTAssertTrue(enDuration.contains("Auto-animate duration"))
        XCTAssertFalse(enDuration.contains("自动"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("autoAnimate: true").contains("Auto-animate: On"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("arrowMode: split").contains("Arrow keys: Split"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("codeTheme: zenburn").contains("Code theme: Zenburn"))
        XCTAssertTrue(MarkdownEditing.friendlyCompletionTitle("monokai").contains("Monokai"))
        L10n.override = savedLang
        let helpEntries = MainActor.assumeIsolated { RevealHelpWindowController.muyanEntries }
        XCTAssertTrue(helpEntries.contains { $0.id == "defaultdiff:canvas" })
    }

    func testLayoutHealthAndTidy() {
        var doc = SlideComposer.newDocument(recipeID: "default")
        doc.values["title"] = .text("  标题  ")
        doc.values["bullets"] = .bullets(["1", "2", "3", "4", "5", "6", ""])
        let issues = SlideLayoutHealth.issues(document: doc, overflow: false)
        XCTAssertTrue(issues.contains { $0.zh.contains("要点偏多") })
        let tidied = SlideLayoutHealth.tidy(doc)
        XCTAssertEqual(tidied.text("title"), "标题")
        XCTAssertEqual(tidied.bullets("bullets").count, 6)
        let overflowIssues = SlideLayoutHealth.issues(document: doc, overflow: true)
        XCTAssertTrue(overflowIssues.contains { $0.zh.contains("溢出") })
        var imgDoc = SlideComposer.newDocument(recipeID: "image-right")
        imgDoc.values["title"] = .text("标题")
        let imgIssues = SlideLayoutHealth.issues(document: imgDoc)
        XCTAssertTrue(imgIssues.contains { $0.zh.contains("需要一张图片") })
        var qDoc = SlideComposer.newDocument(recipeID: "quote")
        let qIssues = SlideLayoutHealth.issues(document: qDoc)
        XCTAssertTrue(qIssues.contains { $0.zh.contains("引用内容") })
    }

    func testImageFigureCaptionsAndFigureCSS() {
        let withAlt = MarkdownPipeline.render(text: "![图注](assets/a.png)").slides[0].html
        XCTAssertTrue(withAlt.contains("figure class=\"muyan-figure\""))
        XCTAssertTrue(withAlt.contains("<figcaption>图注</figcaption>"))
        let noAlt = MarkdownPipeline.render(text: "![](assets/a.png)").slides[0].html
        XCTAssertFalse(noAlt.contains("muyan-figure"))
        let css = RevealJSBridge.templateHTML()
        XCTAssertTrue(css.contains("figure.muyan-figure"))
        XCTAssertTrue(css.contains("column-count: auto"))
        // Full layout figure selectors exist so wrapped captions keep full-bleed.
        XCTAssertTrue(css.contains(".layout-full > figure.muyan-figure > img"))

        var imgDoc = SlideComposer.newDocument(recipeID: "image-right")
        imgDoc.values["title"] = .text("标题")
        imgDoc.values["imagePath"] = .text("assets/a.png")
        let issues = SlideLayoutHealth.issues(document: imgDoc)
        XCTAssertTrue(issues.contains { $0.zh.contains("说明文字") })
    }

    func testDeckDirectivesModel() {
        var diags: [DirectiveDiagnostic] = []
        let raw: [String: Any] = [
            "version": 1, "theme": "gaia", "size": "4:3", "transition": "zoom",
            "backgroundTransition": "convex", "slideNumber": "c/t", "showSlideNumber": "all",
            "autoSlide": 5000, "loop": true, "rtl": false, "shuffle": false, "progress": true,
            "center": false, "navigationMode": "linear", "arrowMode": "split", "mouseWheel": true,
            "autoScaling": false, "codeTheme": "zenburn"
        ]
        let spec = MuyanDirectiveParser.parseDeck(raw, diagnostics: &diags)
        XCTAssertNotNil(spec)
        XCTAssertTrue(diags.isEmpty)
        let d = spec!.deck
        XCTAssertEqual(d.theme, "gaia")
        XCTAssertEqual(d.width, 1024)
        XCTAssertEqual(d.height, 768)
        XCTAssertEqual(d.transition, "zoom")
        XCTAssertEqual(d.backgroundTransition, "convex")
        XCTAssertEqual(d.slideNumber, "c/t")
        XCTAssertEqual(d.showSlideNumber, "all")
        XCTAssertEqual(d.autoSlide, 5000)
        XCTAssertEqual(d.loop, true)
        XCTAssertEqual(d.rtl, false)
        XCTAssertEqual(d.progress, true)
        XCTAssertEqual(d.center, false)
        XCTAssertEqual(d.navigationMode, "linear")
        XCTAssertEqual(d.arrowMode, "split")
        XCTAssertEqual(d.mouseWheel, true)
        XCTAssertEqual(d.autoScaling, false)
        XCTAssertEqual(d.codeTheme, "zenburn")
        let cfg = d.configFields
        XCTAssertEqual(cfg["width"] as? Int, 1024)
        XCTAssertEqual(cfg["loop"] as? Bool, true)
        XCTAssertEqual(cfg["slideNumber"] as? String, "c/t")
        // Invalid deck values produce typed errors.
        var bad: [DirectiveDiagnostic] = []
        let badSpec = MuyanDirectiveParser.parseDeck(["version": 1, "loop": "maybe", "navigationMode": "bogus", "autoSlide": "abc"], diagnostics: &bad)
        XCTAssertNotNil(badSpec)
        XCTAssertEqual(bad.filter { $0.severity == .error }.count, 3)
        // Unquoted YAML 4:3 (sexagesimal 243) is accepted with a warning.
        var warn: [DirectiveDiagnostic] = []
        let unquoted = MuyanDirectiveParser.parseDeck(["version": 1, "size": 243], diagnostics: &warn)
        XCTAssertEqual(unquoted?.deck.width, 1024)
        XCTAssertEqual(unquoted?.deck.height, 768)
        XCTAssertTrue(warn.contains { $0.severity == .warning && $0.key == "size" })
    }

    func testMuyanBackgroundFieldsAndNotesOrder() {
        let md = """
        ---
        muyan:
          version: 1
          globalLayers:
            top: "GLOBAL-TOP"
            bottom: "GLOBAL-BOTTOM"
        ---
        <!-- 开头备注 -->
        ```muyan
        background:
          opacity: 0.7
          video: ./bg.mp4
          iframe: https://example.com
        layers:
          top: "SLIDE-TOP"
        notes: "块备注"
        ```

        # X

        <!-- 行内备注 -->
        """
        let d = MarkdownPipeline.render(text: md)
        let s = d.slides[0]
        XCTAssertEqual(s.meta["data-background-opacity"], "0.7")
        XCTAssertEqual(s.meta["data-background-video"], "./bg.mp4")
        XCTAssertEqual(s.meta["data-background-iframe"], "https://example.com")
        XCTAssertTrue(s.html.contains("SLIDE-TOP"))
        XCTAssertFalse(s.html.contains("GLOBAL-TOP"))
        XCTAssertTrue(s.html.contains("GLOBAL-BOTTOM"))
        let trimmedNotes = s.notes.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        XCTAssertEqual(trimmedNotes, ["开头备注", "块备注", "行内备注"])
        // Slide-level slideTop/slideBottom aliases are mapped to layers.
        let layerAlias = MarkdownPipeline.render(text: "```muyan\nslideTop: \"ALIAS-TOP\"\nslideBottom: \"ALIAS-BOT\"\n```\n# L")
        XCTAssertTrue(layerAlias.slides[0].html.contains("ALIAS-TOP"))
        XCTAssertTrue(layerAlias.slides[0].html.contains("ALIAS-BOT"))
    }

    func testStandaloneExportMuyanConsistency() throws {
        let md = """
        ---
        muyan:
          version: 1
          theme: black
          size: "4:3"
          transition: zoom
        ---
        ```muyan
        layout: center
        background:
          gradient: "linear-gradient(135deg, #000, #fff)"
        autoScaling: false
        ```

        # Export
        """
        let deck = MarkdownPipeline.render(text: md)
        let url = URL(fileURLWithPath: "/tmp/muyan_standalone_\(UUID().uuidString).html")
        let n = try StandaloneHTMLExporter.export(deck: deck, title: "Muyan", to: url)
        XCTAssertEqual(n, 1)
        let html = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(html.contains("\"width\":1024"))
        XCTAssertTrue(html.contains("\"height\":768"))
        XCTAssertTrue(html.contains("layout-center"))
        XCTAssertTrue(html.contains("muyan-bg-gradient"))
        XCTAssertTrue(html.contains("muyan-has-gradient"))
        try? FileManager.default.removeItem(at: url)
    }

    func testMarpBothSideBackgrounds() {
        let md = """
        ![bg left:40%](./left.jpg)
        ![bg right:60%](./right.jpg)

        # Split
        """
        let d = MarkdownPipeline.render(text: md)
        let s = d.slides[0]
        XCTAssertTrue(s.html.contains("./left.jpg"), s.html)
        XCTAssertTrue(s.html.contains("./right.jpg"), s.html)
        XCTAssertTrue(s.html.contains("marp-bg-pane-left"))
        XCTAssertTrue(s.html.contains("marp-bg-pane-right"))
        XCTAssertTrue(s.meta["style"]?.contains("--marp-split-left:40%") == true)
        XCTAssertTrue(s.meta["style"]?.contains("--marp-split-right:60%") == true)
    }

    func testRevealKitTemplateStillRenders() {
        guard let tpl = DeckTemplates.all.first(where: { $0.id == "reveal-kit" }) else {
            XCTFail("reveal-kit template missing"); return
        }
        let md = tpl.build("black", "slide")
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertGreaterThanOrEqual(deck.slides.count, 8)
        XCTAssertFalse(deck.slides.contains { $0.html.isEmpty })
        XCTAssertFalse(deck.diagnostics.contains { $0.severity == .error })
    }

    func testUpdateDeckConfigPrefersMuyanBlock() {
        let src = "---\nmuyan:\n  version: 1\n  theme: league\n---\n\n# A\n"
        let updated = MarkdownPipeline.updateDeckConfig(in: src, updates: ["theme": "gaia", "width": "1024", "height": "768", "slideNumber": ""])
        XCTAssertTrue(updated.contains("  theme: gaia"), updated)
        XCTAssertTrue(updated.contains("  size: \"1024x768\""), updated)
        XCTAssertTrue(updated.contains("  slideNumber: false"), updated)
        XCTAssertFalse(updated.contains("theme: gaia\n---"), updated)
        let deck = MarkdownPipeline.render(text: updated)
        XCTAssertTrue(deck.config["theme"]?.value as? String == "gaia")
        XCTAssertTrue(deck.config["width"]?.value as? Int == 1024)
        // Unsupported old-frontmatter keys still go to top-level.
        let mixed = MarkdownPipeline.updateDeckConfig(in: src, updates: ["autoPlayMedia": "true"])
        XCTAssertTrue(mixed.contains("autoPlayMedia: true"))
        // Legacy document without muyan keeps top-level behavior.
        let legacy = MarkdownPipeline.updateDeckConfig(in: "---\ntheme: black\n---\n# A", updates: ["width": "1024", "height": "768"])
        XCTAssertTrue(legacy.contains("width: 1024") && legacy.contains("height: 768"))
        let legacyOff = MarkdownPipeline.updateDeckConfig(in: "---\nslideNumber: c/t\n---\n# A", updates: ["slideNumber": ""])
        XCTAssertTrue(legacyOff.contains("slideNumber: false"), legacyOff)
    }

    func testUpdateMuyanSlideFieldsAndBackground() {
        let src = "---\nmuyan:\n  version: 1\n---\n```muyan\nlayout: center\ntransition: zoom\nbackground:\n  gradient: \"linear-gradient(#000, #fff)\"\n```\n\n# A\n\n---\n\n# B\n"
        XCTAssertTrue(MarkdownPipeline.slideHasMuyanBlock(0, in: src))
        XCTAssertFalse(MarkdownPipeline.slideHasMuyanBlock(1, in: src))
        let t1 = MarkdownPipeline.updateMuyanSlideField(slideIndex: 0, key: "transition", value: "fade", in: src)
        var d = MarkdownPipeline.render(text: t1)
        XCTAssertEqual(d.slides[0].meta["data-transition"], "fade")
        XCTAssertTrue(t1.contains("transition: fade") && !t1.contains("transition: zoom"))
        let t2 = MarkdownPipeline.updateMuyanSlideBackground(slideIndex: 0, colorHex: "#112233", gradient: nil, in: src)
        d = MarkdownPipeline.render(text: t2)
        XCTAssertEqual(d.slides[0].meta["data-background-color"], "#112233")
        XCTAssertNil(d.slides[0].meta["data-background-gradient"])
        XCTAssertFalse(d.slides[0].html.contains("muyan-bg-gradient"))
        let t3 = MarkdownPipeline.updateMuyanSlideBackground(slideIndex: 0, colorHex: nil, gradient: "linear-gradient(#111, #222)", in: t2)
        d = MarkdownPipeline.render(text: t3)
        XCTAssertNil(d.slides[0].meta["data-background-color"])
        XCTAssertTrue(d.slides[0].html.contains("muyan-bg-gradient"))
        // Legacy slide without muyan block is untouched by these helpers.
        XCTAssertEqual(MarkdownPipeline.updateMuyanSlideField(slideIndex: 1, key: "transition", value: "fade", in: src), src)
    }

    func testUpdateBlockYamlFieldsAndBackground() {
        let src = "```yaml\ntransition: zoom\nbackgroundGradient: \"linear-gradient(#000, #fff)\"\n```\n\n# A\n\n---\n\n```muyan\nlayout: center\n```\n\n# B\n"
        XCTAssertTrue(MarkdownPipeline.slideHasBlockYaml(0, in: src))
        XCTAssertFalse(MarkdownPipeline.slideHasBlockYaml(1, in: src))
        let t1 = MarkdownPipeline.updateBlockYamlField(slideIndex: 0, key: "transition", value: "fade", in: src)
        var d = MarkdownPipeline.render(text: t1)
        XCTAssertEqual(d.slides[0].meta["data-transition"], "fade")
        XCTAssertFalse(t1.contains("transition: zoom"))
        let t2 = MarkdownPipeline.updateBlockYamlBackground(slideIndex: 0, colorHex: "#112233", gradient: nil, in: src)
        d = MarkdownPipeline.render(text: t2)
        XCTAssertEqual(d.slides[0].meta["data-background-color"], "#112233")
        XCTAssertFalse(d.slides[0].html.contains("muyan-bg-gradient"))
        let t3 = MarkdownPipeline.updateBlockYamlBackground(slideIndex: 0, colorHex: nil, gradient: "linear-gradient(#111, #222)", in: t2)
        d = MarkdownPipeline.render(text: t3)
        XCTAssertTrue(d.slides[0].html.contains("muyan-bg-gradient"))
        XCTAssertNil(d.slides[0].meta["data-background-color"])
    }

    func testSlideDuplicateDeleteMove() {
        let src = "---\nmuyan:\n  version: 1\n---\n# A\n\n---\n\n# B\n\n---\n\n# C\n"
        let dup = MarkdownPipeline.duplicateSlide(at: 1, in: src)
        let d1 = MarkdownPipeline.render(text: dup)
        XCTAssertEqual(d1.slides.count, 4)
        XCTAssertTrue(d1.slides[1].html.contains("B") && d1.slides[2].html.contains("B"))
        let del = MarkdownPipeline.deleteSlide(at: 1, in: src)
        let d2 = MarkdownPipeline.render(text: del)
        XCTAssertEqual(d2.slides.count, 2)
        XCTAssertTrue(d2.slides[0].html.contains("A") && d2.slides[1].html.contains("C"))
        let delLast = MarkdownPipeline.deleteSlide(at: 2, in: src)
        let d3 = MarkdownPipeline.render(text: delLast)
        XCTAssertEqual(d3.slides.count, 2)
        XCTAssertTrue(d3.slides[1].html.contains("B"))
        let only = "# Only\n"
        XCTAssertEqual(MarkdownPipeline.deleteSlide(at: 0, in: only), only)
        let moved = MarkdownPipeline.moveSlide(from: 2, to: 0, in: src)
        let d4 = MarkdownPipeline.render(text: moved)
        XCTAssertEqual(d4.slides.count, 3)
        XCTAssertTrue(d4.slides[0].html.contains("C"))
    }

    func testCommandPaletteFilter() {
        let entries: [CommandPaletteController.Entry] = [
            .init(title: "本页布局 › 双栏", detail: "Muyan 指令", keywords: ["两栏", "two columns"], run: {}),
            .init(title: "清除本页换页覆盖", detail: "本页动画", run: {}),
            .init(title: "隐藏本页", detail: "本页可见性", run: {}),
        ]
        XCTAssertEqual(CommandPaletteController.filter(entries, query: "两栏").count, 1)
        XCTAssertEqual(CommandPaletteController.filter(entries, query: "双栏").count, 1)
        XCTAssertEqual(CommandPaletteController.filter(entries, query: "本页 隐藏").count, 1)
        XCTAssertEqual(CommandPaletteController.filter(entries, query: "").count, 3)
    }

    func testAutoScalingFixAddsMuyanBlock() {
        let src = "---\nmuyan:\n  version: 1\n---\n# A\n\n---\n\n# B\n\n---\n\n```muyan\nlayout: center\n```\n\n# C\n"
        let fixed = MarkdownPipeline.setAutoScaling(slideIndex: 1, in: src)
        let deck = MarkdownPipeline.render(text: fixed)
        XCTAssertEqual(deck.slides.count, 3)
        XCTAssertTrue(fixed.contains("autoScaling: true"))
        XCTAssertTrue(deck.diagnostics.filter { $0.severity == .error }.isEmpty)
        // Existing muyan block is updated in place, not duplicated.
        let fixedC = MarkdownPipeline.setAutoScaling(slideIndex: 2, in: fixed)
        let deckC = MarkdownPipeline.render(text: fixedC)
        XCTAssertEqual(deckC.slides.count, 3)
        XCTAssertFalse(deckC.diagnostics.contains { $0.key == "autoScaling" })
    }

    func testFixUnquotedMuyanSize() {
        let src = "---\nmuyan:\n  version: 1\n  size: 16:9\n---\n# A\n"
        let fixed = MarkdownPipeline.fixMuyanSizeQuotes(in: src)
        XCTAssertTrue(fixed.contains("size: \"16:9\""))
        let deck = MarkdownPipeline.render(text: fixed)
        XCTAssertFalse(deck.diagnostics.contains { $0.key == "size" && $0.severity == .warning })
        XCTAssertEqual(MarkdownPipeline.fixMuyanSizeQuotes(in: fixed), fixed)
    }

    func testFixMuyanBackgroundConflict() {
        let src = "---\nmuyan:\n  version: 1\n---\n```muyan\nbackground:\n  color: \"#111111\"\n  image: \"assets/bg.png\"\n  gradient: \"linear-gradient(#111, #222)\"\n```\n\n# A\n"
        let fixed = MarkdownPipeline.fixMuyanBackgroundConflicts(in: src)
        XCTAssertFalse(fixed.contains("color: \"#111111\""))
        XCTAssertFalse(fixed.contains("image: \"assets/bg.png\""))
        XCTAssertTrue(fixed.contains("gradient: \"linear-gradient(#111, #222)\""))
        let deck = MarkdownPipeline.render(text: fixed)
        XCTAssertFalse(deck.diagnostics.contains { $0.key == "background" })
        XCTAssertEqual(MarkdownPipeline.fixMuyanBackgroundConflicts(in: fixed), fixed)
    }

    func testOutlineGeneratorAppendsSlides() {
        let base = "---\nmuyan:\n  version: 1\n---\n# 封面\n"
        let outline = "第一章 概览\n- 背景\n- 目标\n\n第二章 方案\n- 做法\n- 计划\n"
        let out = OutlineGenerator.append(to: base, outline: outline)
        let deck = MarkdownPipeline.render(text: out)
        XCTAssertEqual(deck.slides.count, 3)
        XCTAssertTrue(deck.slides[1].html.contains("第一章 概览"))
        XCTAssertTrue(deck.slides[1].html.contains("背景"))
        XCTAssertTrue(deck.slides[2].html.contains("第二章 方案"))
        XCTAssertTrue(deck.slides[2].html.contains("计划"))
        // Outline-only document has no leading separator.
        let only = OutlineGenerator.append(to: "", outline: "A\n- x")
        XCTAssertFalse(only.hasPrefix("---"))
        XCTAssertEqual(MarkdownPipeline.render(text: only).slides.count, 1)
    }

    func testFragmentListsSupportDashAndOrderedDot() {
        let src = "---\nmuyan:\n  version: 1\n---\n```muyan\nlist: steps\n```\n\n## A\n\n- one\n- two\n\n1. first\n2. second\n"
        let deck = MarkdownPipeline.render(text: src)
        let html = deck.slides[0].html
        XCTAssertTrue(html.contains("marp-fragment-list"))
        XCTAssertEqual(html.components(separatedBy: "<li class=\"fragment\">").count - 1, 4)
    }

    func testSelectionBarLayoutFormatsAreSupported() {
        let values = SelectionFormatBar.layoutFormats.map(\.value)
        XCTAssertTrue(values.contains("two-cols"))
        XCTAssertTrue(values.contains("two-cols-header"))
        for f in SelectionFormatBar.layoutFormats {
            XCTAssertTrue(DirectiveRegistry.layoutValues.contains(f.value), "unsupported layout: \(f.value)")
            XCTAssertFalse(f.zh.isEmpty)
            XCTAssertFalse(f.en.isEmpty)
        }
        // Plain slides without a muyan/yaml block get a .slide comment whose
        // layout directive renders to the canonical layout-* class.
        let plain = "# A\n\nBody\n\n---\n\n# B\n"
        let updated = MarkdownPipeline.updateSlideMeta(slideIndex: 1, updates: ["layout": "two-cols"], in: plain)
        XCTAssertTrue(updated.contains("layout=\"two-cols\""))
        let deck = MarkdownPipeline.render(text: updated)
        XCTAssertTrue(deck.slides[1].meta["class"]?.contains("layout-two-cols") == true)
        XCTAssertFalse(deck.slides[0].meta["class"]?.contains("layout-two-cols") == true)
        // Existing ```muyan blocks are updated in place, not duplicated.
        let blocked = "---\nmuyan:\n  version: 1\n---\n```muyan\nlayout: center\ntransition: fade\n```\n\n# A\n"
        let updatedBlock = MarkdownPipeline.updateMuyanSlideField(slideIndex: 0, key: "layout", value: "two-cols-header", in: blocked)
        XCTAssertTrue(updatedBlock.contains("layout: two-cols-header"))
        XCTAssertFalse(updatedBlock.contains("layout: center"))
        XCTAssertEqual(updatedBlock.components(separatedBy: "layout:").count - 1, 1)
        let blockedDeck = MarkdownPipeline.render(text: updatedBlock)
        XCTAssertTrue(blockedDeck.slides[0].meta["class"]?.contains("layout-two-cols-header") == true)
    }

    func testStylePresetApplyUpdatesThemeAndGradients() {
        let src = "---\nmuyan:\n  version: 1\n  theme: black\n  transition: zoom\n---\n```muyan\nlayout: cover\nbackground:\n  gradient: \"linear-gradient(135deg, #000, #111)\"\n```\n\n# Title\n\n---\n\n<!-- .slide: data-background-gradient=\"linear-gradient(red, blue)\" -->\n# Body\n"
        let out = StylePresets.apply("warm-paper", to: src)
        let deck = MarkdownPipeline.render(text: out)
        XCTAssertEqual(deck.config["theme"]?.value as? String, "beige")
        XCTAssertEqual(deck.config["transition"]?.value as? String, "fade")
        XCTAssertTrue(out.contains("linear-gradient(135deg, #f7f3de, #e8dcc0)"))
        XCTAssertFalse(out.contains("#000, #111"))
        XCTAssertFalse(out.contains("linear-gradient(red, blue)"))
        XCTAssertTrue(out.contains("# Title"))
        XCTAssertEqual(StylePresets.apply("warm-paper", to: out), out)
    }

}
