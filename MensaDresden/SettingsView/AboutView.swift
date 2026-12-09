import SwiftUI
import os.log

struct AboutView: View {
  @Environment(API.self) private var api
  @State private var contributors = Contributor.bundled

  var shortVersion: String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as! String
  }

  var version: String {
    Bundle.main.infoDictionary?["CFBundleVersion"] as! String
  }

  var body: some View {
    ScrollView {
      VStack {
        Image("Icon")
          .resizable()
          .aspectRatio(contentMode: .fit)
          .frame(width: 150)
          .clipShape(.rect(cornerRadius: 30))
          .shadow(radius: 10)

        Text(verbatim: "Mensa Dresden")
          .font(.largeTitle)
          .fontWeight(.medium)

        Text(verbatim: "\(shortVersion) (\(version))")
          .font(.subheadline)
          .foregroundStyle(.gray)
          .padding(.bottom)

        VStack(alignment: .leading) {
          Text("info.developed-by")
            .font(.caption)
            .bold()
            .accessibilityAddTraits(.isHeader)
          Link(destination: URL(string: "https://kilko.de")!) {
            Text(verbatim: "Kilian Költzsch")
          }
          .padding(.bottom, 10)

          Text("info.contributors")
            .font(.caption)
            .bold()
            .accessibilityAddTraits(.isHeader)
          ContributorList(contributors: contributors)
            .padding(.bottom, 10)

          Text("info.image-rights")
            .font(.caption)
            .bold()
            .accessibilityAddTraits(.isHeader)
          Text(verbatim: "Studentenwerk Dresden")
            .padding(.bottom, 10)

          Text("info.icon")
            .font(.caption)
            .bold()
            .accessibilityAddTraits(.isHeader)
          Text("info.nounproject")
            .padding(.bottom, 30)

          Text("info.thanks")
        }
        // Keeps the credits a readable column under the icon on wide screens.
        .frame(maxWidth: 500, alignment: .leading)
        .frame(maxWidth: .infinity)
        .padding(.horizontal)
      }
      .padding(.bottom)
    }
    .task {
      contributors = await api.loadContributors()
    }
    .onAppear {
      Logger.breadcrumb.info("Appear AboutView")
    }
  }
}

private struct ContributorList: View {
  let contributors: [Contributor]
  @ScaledMetric private var avatarSize = 24.0

  var body: some View {
    // Wraps like text, since the number of contributors changes and logins differ in length.
    FlowLayout(spacing: 8) {
      ForEach(contributors) { contributor in
        Link(destination: contributor.profileURL) {
          HStack(spacing: 6) {
            AsyncImage(url: contributor.avatarURL) { image in
              image.resizable()
            } placeholder: {
              Image(systemName: "person.crop.circle.fill")
                .resizable()
                .foregroundStyle(.secondary)
            }
            .frame(width: avatarSize, height: avatarSize)
            .clipShape(.circle)
            .accessibilityHidden(true)

            Text(verbatim: contributor.login)
          }
          .padding(.vertical, 4)
          .padding(.leading, 4)
          .padding(.trailing, 10)
          .background(.fill.tertiary, in: .capsule)
        }
      }
    }
  }
}

private struct FlowLayout: Layout {
  var spacing: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let frames = frames(for: subviews, width: proposal.width ?? .infinity)
    return CGSize(
      width: frames.map(\.maxX).max() ?? 0,
      height: frames.map(\.maxY).max() ?? 0)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    for (subview, frame) in zip(subviews, frames(for: subviews, width: bounds.width)) {
      subview.place(
        at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
        proposal: ProposedViewSize(frame.size))
    }
  }

  private func frames(for subviews: Subviews, width: CGFloat) -> [CGRect] {
    var frames: [CGRect] = []
    var origin = CGPoint.zero
    var rowHeight: CGFloat = 0
    for subview in subviews {
      let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
      if origin.x > 0, origin.x + size.width > width {
        origin = CGPoint(x: 0, y: origin.y + rowHeight + spacing)
        rowHeight = 0
      }
      frames.append(CGRect(origin: origin, size: size))
      origin.x += size.width + spacing
      rowHeight = max(rowHeight, size.height)
    }
    return frames
  }
}

struct InfoView_Previews: PreviewProvider {
  static var previews: some View {
    NavigationStack {
      AboutView()
        .environment(API(settings: Settings()))
    }
  }
}
