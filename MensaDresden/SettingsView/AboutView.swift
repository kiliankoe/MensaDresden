import SwiftUI
import os.log

struct AboutView: View {
  @Environment(API.self) private var api
  @State private var contributors = Contributor.bundled
  @State private var rain: Rain?

  var shortVersion: String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as! String
  }

  var version: String {
    Bundle.main.infoDictionary?["CFBundleVersion"] as! String
  }

  var body: some View {
    ScrollView {
      VStack {
        BouncyIcon { location in
          // One rain at a time keeps the frame rate up under rapid tapping.
          if rain == nil {
            rain = Rain(start: .now, origin: location)
          }
        }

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
    .overlay {
      if let rain {
        FoodRain(start: rain.start, origin: rain.origin) {
          self.rain = nil
        }
        // Global coordinates match the tap location, and the food falls in from the screen's top.
        .ignoresSafeArea()
      }
    }
    .task {
      contributors = await api.loadContributors()
    }
    .onAppear {
      Logger.breadcrumb.info("Appear AboutView")
    }
  }

  private struct Rain {
    let start: Date
    let origin: CGPoint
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

/// The app icon, which springs when tapped. Every few taps it asks for food rain from where it was
/// tapped, in global coordinates.
private struct BouncyIcon: View {
  private static let tapsPerRain = 5

  let onRain: (CGPoint) -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var taps = 0

  var body: some View {
    let reduceMotion = reduceMotion
    Image("Icon")
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: 150)
      .clipShape(.rect(cornerRadius: 30))
      .shadow(radius: 10)
      .keyframeAnimator(initialValue: Wobble(), trigger: taps) { content, wobble in
        content
          .scaleEffect(reduceMotion ? 1 : wobble.scale)
          .rotationEffect(reduceMotion ? .zero : wobble.angle)
      } keyframes: { _ in
        KeyframeTrack(\.scale) {
          SpringKeyframe(0.85, duration: 0.1)
          SpringKeyframe(1, duration: 0.5, spring: .bouncy)
        }
        KeyframeTrack(\.angle) {
          LinearKeyframe(.degrees(-6), duration: 0.08)
          LinearKeyframe(.degrees(5), duration: 0.12)
          SpringKeyframe(.zero, duration: 0.4, spring: .bouncy)
        }
      }
      .onTapGesture(coordinateSpace: .global) { location in
        taps += 1
        if taps.isMultiple(of: Self.tapsPerRain), !reduceMotion {
          onRain(location)
        }
      }
      .sensoryFeedback(trigger: taps) { _, taps in
        taps.isMultiple(of: Self.tapsPerRain) ? .success : .impact(weight: .light)
      }
      .accessibilityHidden(true)
  }

  private struct Wobble {
    var scale = 1.0
    var angle = Angle.zero
  }
}

/// A burst of food emoji thrown up from `origin`, followed by a few seconds of food falling from
/// the top of the view.
private struct FoodRain: View {
  private static let emoji = ["🍝", "🌯", "🥗", "🍛", "🍜", "🥨", "🍕", "🍟", "🥟", "🍰", "☕️", "🍲"]
  /// Emoji are drawn at this size and scaled, so each is laid out once per frame.
  private static let emojiSize: CGFloat = 44
  private static let burstCount = 40
  private static let rainDuration: TimeInterval = 5
  private static let rainCount = 250
  private static let gravity: Double = 1400
  /// Long enough for the last drops, which start at rest above the view, to fall out of it.
  private static let fallTime: TimeInterval = 2

  private struct Particle {
    /// Where the particle starts: `nil` for the burst's origin, else this fraction of the view's
    /// width, just above its top edge.
    let startX: CGFloat?
    let delay: TimeInterval
    let emoji: Int
    let velocity: CGVector
    let spin: Double
    let size: CGFloat
  }

  let start: Date
  let origin: CGPoint
  let onFinish: () -> Void

  @State private var particles: [Particle] =
    (0..<burstCount).map { _ in
      Particle(
        startX: nil,
        delay: 0,
        emoji: emoji.indices.randomElement()!,
        velocity: CGVector(dx: .random(in: -350...350), dy: .random(in: -1100 ... -500)),
        spin: .random(in: -6...6),
        size: .random(in: 24...emojiSize))
    }
    + (0..<rainCount).map { _ in
      Particle(
        startX: .random(in: 0...1),
        delay: .random(in: 0.3...rainDuration),
        emoji: emoji.indices.randomElement()!,
        velocity: CGVector(dx: .random(in: -40...40), dy: .random(in: 0...250)),
        spin: .random(in: -4...4),
        size: .random(in: 24...emojiSize))
    }

  var body: some View {
    TimelineView(.animation) { timeline in
      let elapsed = timeline.date.timeIntervalSince(start)
      Canvas { context, size in
        let emoji = Self.emoji.map {
          context.resolve(Text($0).font(.system(size: Self.emojiSize)))
        }
        for particle in particles {
          let t = elapsed - particle.delay
          guard t > 0 else { continue }
          let startPoint =
            particle.startX.map { CGPoint(x: $0 * size.width, y: -particle.size) } ?? origin
          let position = CGPoint(
            x: startPoint.x + particle.velocity.dx * t,
            y: startPoint.y + particle.velocity.dy * t + Self.gravity * t * t / 2)
          guard position.y < size.height + particle.size else { continue }
          var context = context
          context.translateBy(x: position.x, y: position.y)
          context.rotate(by: .radians(particle.spin * t))
          context.scaleBy(x: particle.size / Self.emojiSize, y: particle.size / Self.emojiSize)
          context.draw(emoji[particle.emoji], at: .zero)
        }
      }
    }
    .allowsHitTesting(false)
    .task {
      try? await Task.sleep(for: .seconds(Self.rainDuration + Self.fallTime))
      onFinish()
    }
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
