import SwiftUI

struct LargeButton<Content: View>: View {
  var textColor = Color.white
  var backgroundColor = Color("CampusCardBlue")

  var content: () -> Content

  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack {
        Spacer()
        content()
          .font(.headline)
          .foregroundStyle(textColor)
          .padding()
        Spacer()
      }

    }
    .background(backgroundColor)
    .clipShape(.rect(cornerRadius: 10))
    .padding(.horizontal)
  }
}

struct LargeButton_Previews: PreviewProvider {
  static var previews: some View {
    LargeButton(
      content: {
        HStack {
          Image(systemName: "hand.thumbsup")
          Text(verbatim: "Upvote")
        }
      },
      action: {})
  }
}
