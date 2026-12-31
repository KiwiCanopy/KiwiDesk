import CoreGraphics
import Foundation

/// Which screens the Space overview covers
/// (`space_overview.screens`, #4528).
public enum SpaceOverviewScreens: String, CaseIterable, Codable, Sendable,
    APIChoiceType
{
    /// Every screen, each with its own Spaces.
    case all
    /// The one under the pointer, with its Spaces alone.
    case pointer
}

/// How high the Space overview draws a Space
/// (`space_overview.space_size`, #4528): a share of its screen's
/// height, or points. Written as `scroll.set_slot_size` takes a size,
/// with no auto.
public enum SpaceOverviewSize: Equatable, Sendable {
    case share(Double)
    case points(CGFloat)

    public static let byDefault = Self.share(0.5)
    static let shares = 0.3...0.8
    static let leastPoints: CGFloat = 100

    /// Points, clamped; nil for zero and below.
    init?(points: Double) {
        guard points.isFinite, points > 0 else { return nil }
        self = .points(max(CGFloat(points), Self.leastPoints))
    }

    /// `"NN%"`, clamped; nil for anything else and for zero and below.
    init?(percent text: String) {
        guard text.hasSuffix("%"), let percent = Double(text.dropLast()),
            percent.isFinite, percent > 0
        else { return nil }
        self = .share(
            min(
                max(percent / 100, Self.shares.lowerBound),
                Self.shares.upperBound
            )
        )
    }

    /// A Space's height on a screen `height` high.
    public func height(on height: CGFloat) -> CGFloat {
        switch self {
        case .share(let share): height * share
        case .points(let points): min(points, height)
        }
    }
}

extension SpaceOverviewSize: Codable {
    /// Strict: a value neither shape takes fails the decode.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let size: Self?
        if let text = try? container.decode(String.self) {
            size = Self(percent: text)
        } else {
            size = Self(points: try container.decode(Double.self))
        }
        guard let size else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "expected points above 0 or \"NN%\""
            )
        }
        self = size
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .share(let share):
            try container.encode(ScrollSize.percentString(share))
        case .points(let points):
            try container.encode(Double(points))
        }
    }
}

extension AppWideSettings {
    /// `gui.json`'s `space_overview` group (#4528) — additive, as
    /// `desktop`.
    struct SpaceOverview: Codable, Equatable {
        var spaceSize: SpaceOverviewSize?
        var showNames: Bool?
        var screens: SpaceOverviewScreens?

        enum CodingKeys: String, CodingKey {
            case spaceSize = "space_size"
            case showNames = "show_names"
            case screens
        }
    }

    var spaceOverview: SpaceOverview {
        SpaceOverview(
            spaceSize: spaceOverviewSize,
            showNames: spaceOverviewShowNames,
            screens: spaceOverviewScreens
        )
    }

    /// `group`'s values, the default for each it leaves out.
    mutating func adoptSpaceOverview(_ group: SpaceOverview?) {
        let plain = AppWideSettings()
        spaceOverviewSize = group?.spaceSize ?? plain.spaceOverviewSize
        spaceOverviewShowNames =
            group?.showNames ?? plain.spaceOverviewShowNames
        spaceOverviewScreens = group?.screens ?? plain.spaceOverviewScreens
    }
}
