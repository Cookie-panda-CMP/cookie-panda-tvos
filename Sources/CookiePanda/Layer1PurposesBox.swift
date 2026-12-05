import SwiftUI

/// The layer-1 purposes and special features (GVL names, TCF check #7) as a list
/// on a light tint under the notice: "PURPOSES", one bullet per name, then the
/// special features. Names come from ``Layer1Disclosure/items(names:purposeIds:specialFeatureIds:useStack:)``;
/// only the layout is ours.
struct Layer1PurposesBox: View {
    struct Style {
        let pad: CGFloat, radius: CGFloat, cap: CGFloat, item: CGFloat, itemSpacing: CGFloat, sf: CGFloat, gap: CGFloat
        /// 1080p points on tvOS.
        static let tv = Style(pad: 24, radius: 16, cap: 15, item: 20, itemSpacing: 5, sf: 18, gap: 8)
        static let phone = Style(pad: 14, radius: 12, cap: 11, item: 13, itemSpacing: 3, sf: 12, gap: 6)

        /// The same style with the corner radius of `behavior.button_shape` and,
        /// for the TV layouts that need it, another item size (the special
        /// features line keeps its size, as on every TV SDK).
        func with(radius: CGFloat, item: CGFloat? = nil) -> Style {
            Style(pad: pad, radius: radius, cap: cap, item: item ?? self.item, itemSpacing: itemSpacing, sf: sf, gap: gap)
        }
    }

    let items: Layer1Disclosure.Items
    let purposesLabel: String
    let specialFeaturesLabel: String
    let ink: Color
    let style: Style

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: style.gap) {
                Text(purposesLabel.uppercased())
                    .font(.system(size: style.cap, weight: .bold))
                    .tracking(style.cap * 0.08)
                    .foregroundStyle(ink.opacity(0.6))
                ForEach(Array(items.purposes.enumerated()), id: \.offset) { _, name in
                    HStack(alignment: .firstTextBaseline, spacing: style.item * 0.5) {
                        Text("•").foregroundStyle(ink.opacity(0.6))
                        Text(name)
                            .foregroundStyle(ink.opacity(0.85))
                            .lineSpacing(style.itemSpacing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(size: style.item))
                }
                if !items.specialFeatures.isEmpty {
                    Text("\(specialFeaturesLabel): \(items.specialFeatures.joined(separator: ", "))")
                        .font(.system(size: style.sf))
                        .foregroundStyle(ink.opacity(0.65))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, style.pad)
            .padding(.vertical, style.pad * 0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: style.radius).fill(ink.opacity(0.05)))
        }
    }
}
