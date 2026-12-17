import XCTest
@testable import Muyan

final class PreflightRepairTests: XCTestCase {

    func testFixesInvalidDeckAndSlideEnums() {
        let md = """
        ---
        muyan:
          version: 1
          theme: dark
          transition: bogus
          transitionSpeed: fast
          navigationMode: grid
          arrowMode: wrong
          codeTheme: monokai
          marpListFragments: nope
          size: 16:9
        ---

        # 第一页

        ```muyan
        transition: fade
        visibility: hidden
        paginate: skip
        list: bad
        autoScaling: maybe
        autoAnimate: yep
        ```

        slide body
        """
        let fixed = PreflightRepair.fixInvalidEnums(in: md)
        XCTAssertFalse(fixed.contains("transition: bogus"))
        XCTAssertTrue(fixed.contains("  transitionSpeed: fast"))
        XCTAssertTrue(fixed.contains("  navigationMode: grid"))
        XCTAssertFalse(fixed.contains("arrowMode: wrong"))
        XCTAssertTrue(fixed.contains("  codeTheme: monokai"))
        XCTAssertFalse(fixed.contains("marpListFragments: nope"))
        XCTAssertTrue(fixed.contains("  size: 16:9"))
        XCTAssertTrue(fixed.contains("transition: fade"))
        XCTAssertTrue(fixed.contains("visibility: hidden"))
        XCTAssertTrue(fixed.contains("paginate: skip"))
        XCTAssertFalse(fixed.contains("list: bad"))
        XCTAssertFalse(fixed.contains("autoScaling: maybe"))
        XCTAssertFalse(fixed.contains("autoAnimate: yep"))
        XCTAssertTrue(fixed.contains("  theme: dark"))
        // Idempotent
        XCTAssertEqual(fixed, PreflightRepair.fixInvalidEnums(in: fixed))
        // Diagnostics from invalid enums are cleared by the repair.
        let deck = MarkdownPipeline.render(text: md)
        XCTAssertTrue(deck.diagnostics.contains { $0.severity == .error })
        let clean = MarkdownPipeline.render(text: fixed)
        XCTAssertFalse(clean.diagnostics.contains { $0.severity == .error })
    }

    func testInlineCommentsAndQuotes() {
        let md = """
        ---
        muyan:
          version: 1
          transition: fade # valid comment
          backgroundTransition: bogus # remove me
          transitionSpeed: "fast"
          navigationMode: 'grid'
        ---

        ```muyan
        transition: "Fade" # quoted valid
        visibility: "Hidden"
        paginate: 'skip' # quoted enum
        list: steps # keep
        autoScaling: off
        autoAnimate: YES
        background:
          color: "#ff0000"
          transition: invalid # nested invalid
        ```
        """
        let fixed = PreflightRepair.fixInvalidEnums(in: md)
        XCTAssertTrue(fixed.contains("  transition: fade # valid comment"))
        XCTAssertFalse(fixed.contains("backgroundTransition: bogus"))
        XCTAssertTrue(fixed.contains("  transitionSpeed: \"fast\""))
        XCTAssertTrue(fixed.contains("  navigationMode: 'grid'"))
        XCTAssertTrue(fixed.contains("transition: \"Fade\" # quoted valid"))
        XCTAssertTrue(fixed.contains("visibility: \"Hidden\""))
        XCTAssertTrue(fixed.contains("paginate: 'skip' # quoted enum"))
        XCTAssertTrue(fixed.contains("list: steps # keep"))
        XCTAssertTrue(fixed.contains("autoScaling: off"))
        XCTAssertTrue(fixed.contains("autoAnimate: YES"))
        XCTAssertTrue(fixed.contains("color: \"#ff0000\""))
        XCTAssertFalse(fixed.contains("transition: invalid"))
        XCTAssertEqual(fixed, PreflightRepair.fixInvalidEnums(in: fixed))
    }

    func testBooleanVariantsAcrossDeckAndSlide() {
        let valid = ["true", "false", "TRUE", "False", "yes", "no", "on", "off", "1", "0"]
        for v in valid {
            let md = """
            ---
            muyan:
              version: 1
              autoScaling: \(v)
              loop: \(v)
              progress: \(v)
            ---

            ```muyan
            autoScaling: \(v)
            autoAnimate: \(v)
            ```
            """
            XCTAssertEqual(PreflightRepair.fixInvalidEnums(in: md), md, "expected \(v) to be valid")
        }
        let bad = """
        ---
        muyan:
          version: 1
          autoScaling: sometimes
          loop: 2
          progress: maybe
        ---

        ```muyan
        autoScaling: sometimes
        autoAnimate: perhaps
        ```
        """
        let fixed = PreflightRepair.fixInvalidEnums(in: bad)
        XCTAssertFalse(fixed.contains("sometimes"))
        XCTAssertFalse(fixed.contains("loop: 2"))
        XCTAssertFalse(fixed.contains("progress: maybe"))
        XCTAssertFalse(fixed.contains("autoAnimate: perhaps"))
        XCTAssertFalse(fixed.contains("autoScaling: true"))
    }

    func testCaseSensitivityMatchesParser() {
        let md = """
        ---
        muyan:
          version: 1
          transitionSpeed: Fast
          navigationMode: Grid
          arrowMode: Split
          codeTheme: Monokai
          transition: FADE
        ---

        ```muyan
        visibility: HIDDEN
        paginate: TRUE
        list: Steps
        autoScaling: ON
        ```
        """
        let fixed = PreflightRepair.fixInvalidEnums(in: md)
        // transitionSpeed / navigationMode are parsed case-sensitively.
        XCTAssertFalse(fixed.contains("transitionSpeed: Fast"))
        XCTAssertFalse(fixed.contains("navigationMode: Grid"))
        // Lowercased-by-parser enums stay valid.
        XCTAssertTrue(fixed.contains("arrowMode: Split"))
        XCTAssertTrue(fixed.contains("codeTheme: Monokai"))
        XCTAssertTrue(fixed.contains("transition: FADE"))
        XCTAssertTrue(fixed.contains("visibility: HIDDEN"))
        XCTAssertTrue(fixed.contains("paginate: TRUE"))
        XCTAssertTrue(fixed.contains("list: Steps"))
        XCTAssertTrue(fixed.contains("autoScaling: ON"))
        XCTAssertEqual(fixed, PreflightRepair.fixInvalidEnums(in: fixed))
    }

    func testIgnoresOtherFrontmatterAndCodeFences() {
        let md = """
        ---
        theme: dark
        transition: bogus
        muyan:
          version: 1
          transition: fade
        ---

        ```yaml
        transition: bogus
        muyan:
          codeTheme: nope
        ```

        ````markdown
        ```muyan
        transition: bogus
        ```
        ````

        ~~~muyan
        visibility: bogus
        ~~~

        # Slide

        ```muyan
        list: bogus
        transition: slide
        ```

        ```swift
        let x = "visibility: bogus"
        ```
        """
        let fixed = PreflightRepair.fixInvalidEnums(in: md)
        // Legacy top-level frontmatter key is outside `muyan:`.
        XCTAssertTrue(fixed.contains("transition: bogus\nmuyan:"))
        // Other YAML fences and nested fenced muyan are untouched.
        XCTAssertTrue(fixed.contains("```yaml\ntransition: bogus\nmuyan:\n  codeTheme: nope\n```"))
        XCTAssertTrue(fixed.contains("````markdown\n```muyan\ntransition: bogus\n```\n````"))
        XCTAssertTrue(fixed.contains("~~~muyan\nvisibility: bogus\n~~~"))
        // Real slide block repaired.
        XCTAssertFalse(fixed.contains("list: bogus"))
        XCTAssertTrue(fixed.contains("transition: slide"))
        XCTAssertTrue(fixed.contains("let x = \"visibility: bogus\""))
        XCTAssertEqual(fixed, PreflightRepair.fixInvalidEnums(in: fixed))
    }

    func testNestedDefaultsBackgroundAndAutoAnimate() {
        let md = """
        ---
        muyan:
          version: 1
          defaults:
            transition: bogus
            visibility: hidden
            paginate: nope
            autoAnimate:
              enabled: maybe
              duration: 1s
              restart: nope
            background:
              image: bg.png
              transition: bad
          advanced:
            transition: definitely-invalid
          globalLayers:
            top: "transition: bogus"
        ---

        ```muyan
        autoAnimate:
          enabled: sometimes
          restart: perhaps
          duration: 0.5s
          id: group
        layers:
          top: "visibility: bogus"
        notes: |
          transition: definitely-bogus
          visibility: nope
        ```
        """
        let fixed = PreflightRepair.fixInvalidEnums(in: md)
        // defaults slide keys repaired
        XCTAssertFalse(fixed.contains("transition: bogus\n    visibility"))
        XCTAssertTrue(fixed.contains("visibility: hidden"))
        XCTAssertFalse(fixed.contains("paginate: nope"))
        // nested autoAnimate booleans repaired, other fields kept
        XCTAssertFalse(fixed.contains("enabled: maybe"))
        XCTAssertTrue(fixed.contains("duration: 1s"))
        XCTAssertFalse(fixed.contains("restart: nope"))
        // nested background transition repaired, image kept
        XCTAssertTrue(fixed.contains("image: bg.png"))
        XCTAssertFalse(fixed.contains("transition: bad"))
        // advanced / globalLayers are opaque passthrough
        XCTAssertTrue(fixed.contains("advanced:\n    transition: definitely-invalid"))
        XCTAssertTrue(fixed.contains("top: \"transition: bogus\""))
        // slide autoAnimate mapping parent kept; invalid child bools removed
        XCTAssertTrue(fixed.contains("autoAnimate:"))
        XCTAssertFalse(fixed.contains("enabled: sometimes"))
        XCTAssertFalse(fixed.contains("restart: perhaps"))
        XCTAssertTrue(fixed.contains("duration: 0.5s"))
        XCTAssertTrue(fixed.contains("id: group"))
        // block scalar under notes and opaque layers untouched
        XCTAssertTrue(fixed.contains("transition: definitely-bogus"))
        XCTAssertTrue(fixed.contains("visibility: nope"))
        XCTAssertTrue(fixed.contains("top: \"visibility: bogus\""))
        XCTAssertEqual(fixed, PreflightRepair.fixInvalidEnums(in: fixed))
    }

    func testEmptyScalarValuesRemovedButAutoAnimateMappingKept() {
        let md = """
        ---
        muyan:
          version: 1
          transition:
          codeTheme: # comment only
        ---

        ```muyan
        transition:
        paginate: # null
        autoAnimate:
          enabled: false
        ```
        """
        let fixed = PreflightRepair.fixInvalidEnums(in: md)
        let expected = """
        ---
        muyan:
          version: 1
        ---

        ```muyan
        autoAnimate:
          enabled: false
        ```
        """
        XCTAssertEqual(fixed, expected)
        XCTAssertEqual(fixed, PreflightRepair.fixInvalidEnums(in: fixed))
    }

    func testPreservesIndentationCommentsAndUnchangedText() {
        let clean = """
        ---
        title: Demo
        muyan:
          version: 1
          theme: serif
          transition: fade
          size: "16:9"
        ---

        # Hello

        ```muyan
        visibility: hidden
        background:
          color: "#123456"
        ```
        """
        XCTAssertEqual(PreflightRepair.fixInvalidEnums(in: clean), clean)

        let withComment = """
        ---
        muyan:
          version: 1
          # keep this comment
          transition: bogus
          codeTheme: zenburn # inline
        ---

        ```muyan
          visibility: nope
          list: steps
        ```
        """
        let fixed = PreflightRepair.fixInvalidEnums(in: withComment)
        XCTAssertTrue(fixed.contains("  # keep this comment"))
        XCTAssertFalse(fixed.contains("transition: bogus"))
        XCTAssertTrue(fixed.contains("codeTheme: zenburn # inline"))
        XCTAssertFalse(fixed.contains("visibility: nope"))
        XCTAssertTrue(fixed.contains("  list: steps"))
    }

    func testCRLFPreservedAndIdempotent() {
        let md = "---\r\nmuyan:\r\n  version: 1\r\n  transition: bogus\r\n  codeTheme: monokai\r\n---\r\n\r\n```muyan\r\nlist: bogus\r\n```\r\n"
        let fixed = PreflightRepair.fixInvalidEnums(in: md)
        XCTAssertFalse(fixed.contains("transition: bogus"))
        XCTAssertFalse(fixed.contains("list: bogus"))
        XCTAssertTrue(fixed.contains("codeTheme: monokai\r\n"))
        XCTAssertFalse(fixed.replacingOccurrences(of: "\r\n", with: "").contains("\n"))
        XCTAssertEqual(fixed, PreflightRepair.fixInvalidEnums(in: fixed))
    }

    func testRepairComposesExistingFixes() {
        let md = """
        ---
        muyan:
          version: 1
          size: 16:9
          transition: bogus
          codeTheme: unknown
        ---

        ```muyan
        visibility: wrong
        background:
          color: "#000000"
          image: bg.png
          transition: nope
        ```
        """
        let fixed = PreflightRepair.repair(in: md)
        XCTAssertTrue(fixed.contains("size: \"16:9\""))
        XCTAssertFalse(fixed.contains("transition: bogus"))
        XCTAssertFalse(fixed.contains("codeTheme: unknown"))
        XCTAssertFalse(fixed.contains("visibility: wrong"))
        // gradient > image > color: color shadowed by image removed
        XCTAssertTrue(fixed.contains("image: bg.png"))
        XCTAssertFalse(fixed.contains("color: \"#000000\""))
        XCTAssertFalse(fixed.contains("transition: nope"))
        XCTAssertEqual(fixed, PreflightRepair.repair(in: fixed))

        let clean = """
        ---
        muyan:
          version: 1
          size: "16:9"
          transition: fade
        ---

        ```muyan
        visibility: hidden
        ```
        """
        XCTAssertEqual(PreflightRepair.repair(in: clean), clean)
    }
}
