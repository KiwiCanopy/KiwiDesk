import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Maximize table's pop-ups fit their columns in every shipped
/// catalog at the narrowest card (#3255, #4152 ▸ lane 7). A menu
/// pop-up draws at its widest item, so the widths are measured from
/// the real cells, hosted per catalog, never restated here: a
/// translation that grows is what reds this.
///
/// It cannot see a padding a later change adds beside the ones read
/// here.
///
/// Main-actor spend: about nine small hosted views per catalog.
@Suite("Maximize columns fit (#3255)")
@MainActor
struct MaximizeColumnFitTests {
    private static let anchor = SettingKey.behaviour(.maximizeAnchor)

    private static func width(_ view: some View) -> CGFloat {
        NSHostingView(rootView: view).fittingSize.width
    }

    /// The widest closed share pop-ups: the longest preset, an odd
    /// percent and a length, with a wide screen's points or none.
    private static func shares(on region: MaximizeRegion?) -> [CGFloat] {
        let lengths: [MaximizeLength] = [
            .fraction(0.75), .fraction(0.37), .points(2560),
        ]
        return lengths.map {
            width(
                MaximizeSharePopUp(
                    value: .constant($0),
                    axis: .height,
                    region: region,
                    label: "",
                    column: ""
                )
            )
        }
    }

    /// A heading wraps between words, so its widest one has to fit; a
    /// script without spaces wraps anywhere.
    private static func widestWord(
        ofHeading key: SettingKey,
        _ code: String
    ) -> CGFloat {
        let text =
            key == anchor
            ? L("layout_defaults.maximize.from", "From")
            : MaximizeCard.control(key)?.text ?? ""
        let perCharacter = code == "ja" || code.hasPrefix("zh")
        let words =
            perCharacter
            ? text.map(String.init)
            : text.split(separator: " ").map(String.init)
        return words.map { width(Text($0).font(.callout)) }.max() ?? 0
    }

    @Test("every catalog's cells fit the card and its drawer")
    func cellsFit() {
        defer { LocalizationManager.shared.select("en") }
        let codes = LocaleCatalog.availableLocales() + ["en"]
        #expect(codes.count >= 11, "the catalogs did not list")
        let card =
            SettingsShellWidth.narrowestColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
        let wide = MaximizeRegion(
            bounds: CGRect(x: 0, y: 0, width: 5120, height: 2880)
        )
        // A drawer's shapes have no screen connected, so no points.
        let places: [(String, CGFloat, MaximizeRegion?)] = [
            ("card", card, wide),
            ("drawer", card - SettingsMetrics.dependentWellInset * 2, nil),
        ]
        for code in codes {
            LocalizationManager.shared.select(code)
            let row = MaximizeShapeRow(
                model: makeTestModel(),
                shape: .laptop,
                screens: [],
                from: 0
            )
            let from = Self.width(row.cell(Self.anchor))
            #expect(from > 40, "\(code) From measured nothing")
            let column = (card - from - 2 * MaximizeTable.spacing) / 2
            for key in LayoutDefaultsRowOrder.maximizeColumns {
                let room = key == Self.anchor ? from : column
                let word = Self.widestWord(ofHeading: key, code)
                #expect(word > 10, "\(code) a heading measured nothing")
                #expect(word <= room, "\(code) \(key.id) breaks a word")
            }
            for (place, interior, region) in places {
                let room = (interior - from - 2 * MaximizeTable.spacing) / 2
                for share in Self.shares(on: region) {
                    #expect(share > 40, "\(code) a share measured nothing")
                    #expect(
                        share <= room,
                        "\(code) \(place): \(share) in \(room)"
                    )
                }
            }
        }
    }

    /// Hosted, so the split is SwiftUI's own: From trails at its
    /// width and the shares are equal, whatever their content.
    @Test("From keeps its width and the shares split the rest")
    func split() {
        let keys = LayoutDefaultsRowOrder.maximizeColumns
        #expect(keys.count == 3)
        #expect(keys.last == Self.anchor)
        final class Seen { var widths: [String: CGFloat] = [:] }
        let seen = Seen()
        let view = HStack(spacing: MaximizeTable.spacing) {
            ForEach(keys, id: \.id) { key in
                Color.clear.frame(width: key == keys[0] ? 110 : 40)
                    .maximizeColumn(key, from: 150)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.size.width
                    } action: {
                        seen.widths[key.id] = $0
                    }
            }
        }
        .frame(width: 452, height: 20)
        let host = NSHostingView(rootView: view)
        host.setFrameSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        #expect(seen.widths[keys[0].id] == 143)
        #expect(seen.widths[keys[1].id] == 143)
        #expect(seen.widths[keys[2].id] == 150)
    }

    @Test("From keeps its widest row's pop-up")
    func widestRowWins() {
        let pairs: [(CGFloat, CGFloat)] = [(100, 150), (150, 100)]
        for (first, second) in pairs {
            var from = first
            MaximizeFromWidth.reduce(value: &from) { second }
            #expect(from == 150)
        }
    }

    @Test("the cells and the headings frame through one width")
    func wiring() throws {
        let dir = "Sources/KiwiDesk/Settings/Components/Layouts/"
        func flat(_ name: String) throws -> String {
            try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(dir + name)
            )
            .filter { !$0.isWhitespace }
        }
        let row = try flat("MaximizeShapeRow.swift")
        #expect(
            row.contains(
                "cell(key).measuresFrom(key).maximizeColumn(key,from:from)"
            )
        )
        let card = try flat("MaximizeCard.swift")
        #expect(
            card.contains(
                "headingCell(key).multilineTextAlignment(.leading)"
                    + ".fixedSize(horizontal:false,vertical:true)"
                    + ".maximizeColumn(key,from:from)"
            )
        )
        #expect(
            card.contains(
                ".onPreferenceChange(MaximizeFromWidth.self){from=$0}"
            )
        )
        // The card and its drawer draw the same blocks.
        #expect(card.contains("headerblocks(shown)"))
        #expect(card.contains("{blocks(hidden)}"))
    }
}
