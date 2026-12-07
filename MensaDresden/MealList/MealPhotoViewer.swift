import SwiftUI
import UIKit

/// Shows a meal photo across the whole screen. Pinch or double tap zooms it. The close button or, at normal
/// size, swiping the photo away closes it.
/// Present it without animation, since it fades itself in and out.
struct MealPhotoViewer: View {
  let url: URL
  let title: String
  @Binding var isPresented: Bool

  @State private var image: UIImage?
  @State private var loadFailed = false
  @State private var isShown = false
  /// How far the photo has been swiped towards closing, from 0 to 1.
  @State private var swipeProgress: CGFloat = 0

  var body: some View {
    ZStack(alignment: .topTrailing) {
      Color.black
        .opacity(1 - swipeProgress)
        .ignoresSafeArea()

      Group {
        if let image {
          ZoomableImage(
            image: image,
            title: title,
            onSwipeProgress: { swipeProgress = $0 },
            onSwipeAway: close
          )
          .ignoresSafeArea()
        } else if loadFailed {
          Image(systemName: "photo")
            .font(.largeTitle)
            .foregroundStyle(.secondary)
        } else {
          ProgressView()
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)

      Button(action: close) {
        Image(systemName: "xmark")
          .font(.body.weight(.semibold))
          .frame(width: 44, height: 44)
          .background(.ultraThinMaterial, in: Circle())
      }
      .tint(.white)
      .accessibilityLabel(Text("close"))
      .accessibilityIdentifier("photo-viewer.close")
      .opacity(1 - swipeProgress)
      .padding()
    }
    .opacity(isShown ? 1 : 0)
    .accessibilityAction(.escape, close)
    .environment(\.colorScheme, .dark)
    .statusBarHidden()
    .presentationBackground(.clear)
    .onAppear {
      withAnimation(.easeOut(duration: 0.2)) { isShown = true }
    }
    .task {
      do {
        let (data, _) = try await URLSession.shared.data(from: url)
        image = UIImage(data: data)
        loadFailed = image == nil
      } catch {
        loadFailed = true
      }
    }
  }

  private func close() {
    guard isShown else { return }
    withAnimation(.easeIn(duration: 0.2)) {
      isShown = false
    } completion: {
      var transaction = Transaction()
      transaction.disablesAnimations = true
      withTransaction(transaction) { isPresented = false }
    }
  }
}

private struct ZoomableImage: UIViewRepresentable {
  let image: UIImage
  let title: String
  let onSwipeProgress: (CGFloat) -> Void
  let onSwipeAway: () -> Void

  func makeUIView(context: Context) -> Container {
    let container = Container(zoomableView: ZoomableImageView(image: image))
    let view = container.zoomableView
    view.isAccessibilityElement = true
    view.accessibilityIdentifier = "meal-photo-viewer"
    view.accessibilityTraits = .image
    return container
  }

  func updateUIView(_ container: Container, context: Context) {
    let view = container.zoomableView
    view.accessibilityLabel = title
    view.onSwipeProgress = onSwipeProgress
    view.onSwipeAway = onSwipeAway
  }

  /// Sizes the zoomable view through bounds and center, which stay valid while a swipe moves it with a transform.
  final class Container: UIView {
    fileprivate let zoomableView: ZoomableImageView

    fileprivate init(zoomableView: ZoomableImageView) {
      self.zoomableView = zoomableView
      super.init(frame: .zero)
      addSubview(zoomableView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layoutSubviews() {
      super.layoutSubviews()
      zoomableView.bounds.size = bounds.size
      zoomableView.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }
  }
}

/// A scroll view zooms and pans natively. At normal size, a vertical pan moves the whole view instead, to close it.
private final class ZoomableImageView: UIScrollView, UIScrollViewDelegate,
  UIGestureRecognizerDelegate
{
  var onSwipeProgress: (CGFloat) -> Void = { _ in }
  var onSwipeAway: () -> Void = {}

  private let imageView: UIImageView
  private let swipeRecognizer = UIPanGestureRecognizer()
  /// The bounds size the zoom scales were last computed for, to refit only after a size change such as rotation.
  private var fittedSize: CGSize = .zero

  private var isFitted: Bool { zoomScale <= minimumZoomScale + 0.001 }

  init(image: UIImage) {
    imageView = UIImageView(image: image)
    super.init(frame: .zero)
    addSubview(imageView)
    delegate = self
    showsHorizontalScrollIndicator = false
    showsVerticalScrollIndicator = false
    contentInsetAdjustmentBehavior = .never
    decelerationRate = .fast

    let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom))
    doubleTap.numberOfTapsRequired = 2
    addGestureRecognizer(doubleTap)

    swipeRecognizer.addTarget(self, action: #selector(swipe))
    // Two fingers pinch, and lifting them one after the other would look like a fast swipe.
    swipeRecognizer.maximumNumberOfTouches = 1
    swipeRecognizer.delegate = self
    addGestureRecognizer(swipeRecognizer)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard bounds.size != fittedSize, bounds.width > 0, bounds.height > 0 else { return }
    fittedSize = bounds.size

    let imageSize = imageView.bounds.size
    let fitScale = min(bounds.width / imageSize.width, bounds.height / imageSize.height)
    let wasFitted = isFitted
    minimumZoomScale = fitScale
    maximumZoomScale = fitScale * 4
    zoomScale = wasFitted ? fitScale : min(max(zoomScale, fitScale), maximumZoomScale)
    centerImage()
    if wasFitted {
      contentOffset = CGPoint(x: -contentInset.left, y: -contentInset.top)
    }
  }

  /// Insets an image smaller than the screen, so it stays centered instead of sticking to the top left.
  private func centerImage() {
    let horizontal = max(0, (bounds.width - contentSize.width) / 2)
    let vertical = max(0, (bounds.height - contentSize.height) / 2)
    let inset = UIEdgeInsets(top: vertical, left: horizontal, bottom: vertical, right: horizontal)
    if contentInset != inset {
      contentInset = inset
    }
  }

  func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

  func scrollViewDidZoom(_ scrollView: UIScrollView) { centerImage() }

  @objc private func toggleZoom(_ tap: UITapGestureRecognizer) {
    guard isFitted else {
      setZoomScale(minimumZoomScale, animated: true)
      return
    }
    let scale = min(minimumZoomScale * 3, maximumZoomScale)
    let point = tap.location(in: imageView)
    let size = CGSize(width: bounds.width / scale, height: bounds.height / scale)
    zoom(
      to: CGRect(
        origin: CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2), size: size),
      animated: true)
  }

  // MARK: Swiping away

  override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
    guard recognizer === swipeRecognizer else {
      return super.gestureRecognizerShouldBegin(recognizer)
    }
    let velocity = swipeRecognizer.velocity(in: self)
    return isFitted && abs(velocity.y) > abs(velocity.x)
  }

  // The scroll view's own pan can't move a fitted image, so it may run alongside.
  func gestureRecognizer(
    _ recognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
  ) -> Bool {
    Set([ObjectIdentifier(recognizer), ObjectIdentifier(other)])
      == Set([ObjectIdentifier(swipeRecognizer), ObjectIdentifier(panGestureRecognizer)])
  }

  // Ends a swipe that started just before a pinch.
  func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) {
    swipeRecognizer.isEnabled = false
    swipeRecognizer.isEnabled = true
  }

  @objc private func swipe(_ pan: UIPanGestureRecognizer) {
    // Measured in the superview, since the view itself moves with the finger.
    let translation = pan.translation(in: superview)
    let distanceToClose = bounds.height / 3

    switch pan.state {
    case .changed:
      transform = CGAffineTransform(translationX: translation.x, y: translation.y)
      onSwipeProgress(min(abs(translation.y) / distanceToClose, 1))
    case .ended:
      let velocity = pan.velocity(in: superview).y
      guard abs(translation.y) > distanceToClose / 2 || abs(velocity) > 800 else {
        snapBack()
        return
      }
      let direction: CGFloat = (abs(velocity) > 800 ? velocity : translation.y) < 0 ? -1 : 1
      withAnimation(.easeOut(duration: 0.2)) { onSwipeProgress(1) }
      UIView.animate(withDuration: 0.2) {
        self.transform = CGAffineTransform(
          translationX: translation.x, y: direction * self.bounds.height)
      } completion: { _ in
        self.onSwipeAway()
      }
    case .cancelled, .failed:
      snapBack()
    default:
      break
    }
  }

  private func snapBack() {
    withAnimation(.spring(duration: 0.3)) { onSwipeProgress(0) }
    UIView.animate(
      withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0
    ) {
      self.transform = .identity
    }
  }
}
