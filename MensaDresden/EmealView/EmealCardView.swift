import SwiftUI

struct EmealCardView: View {
  var amount: Double
  var actualAmount: Double
  var lastTransaction: Double
  var lastScan: Date?

  var amountIsEstimated: Bool {
    amount != actualAmount
  }

  @State private var isShowingEstimationExplanation = false

  var lastScanned: some View {
    VStack(alignment: .leading) {
      if let lastScan = lastScan {
        Text("emeal.last-scanned")
          .font(.caption.smallCaps())
          .foregroundStyle(.black)
          .padding(.top, 8)
        Text(Formatter.string(for: lastScan, dateStyle: .medium, timeStyle: .short))
          .font(.subheadline)
          .foregroundStyle(.black)
      }
    }
    .padding(.leading)
    .offset(y: -5)
  }

  var mainBody: some View {
    VStack(alignment: .leading) {
      Text("emeal.balance")
        .font(.headline.smallCaps())
        .foregroundStyle(.white)

      HStack(alignment: .lastTextBaseline) {
        Text("\(amount, specifier: "%.2f")€")
          .font(.system(size: 50))
          .foregroundStyle(.white)
          .if(amountIsEstimated) {
            $0.italic()
          }
        if amountIsEstimated {
          Button(
            action: {
              self.isShowingEstimationExplanation.toggle()
            },
            label: {
              Image(systemName: "questionmark.circle.fill")
                .foregroundStyle(.white)
            })
        }
      }
      .padding(.bottom, 16)

      if !amountIsEstimated {
        Text("emeal.last-transaction")
          .font(.subheadline.smallCaps())
          .foregroundStyle(.white)
        Text("\(lastTransaction, specifier: "%.2f")€")
          .font(.title)
          .foregroundStyle(.white)
      }
    }
    .padding(.leading)
  }

  var body: some View {
    ZStack(alignment: .bottomLeading) {
      ZStack(alignment: .topLeading) {
        CampuscardView()
          .clipShape(.rect(cornerRadius: 10))
          .shadow(radius: 10)
        mainBody
          .shadow(radius: 1)
          .padding(.vertical)
      }
      lastScanned
    }
    .alert(
      Text("emeal.estimation-explanation-title"),
      isPresented: $isShowingEstimationExplanation,
      actions: {
        Button(role: .cancel, action: {}) {
          Text("emeal.estimation-explanation-ok-action")
        }
      },
      message: {
        Text(
          verbatim: String(
            format: String(localized: "emeal.estimation-explanation-text"), locale: .current,
            self.actualAmount))
      }
    )
  }
}

struct EmealCardView_Previews: PreviewProvider {
  static var previews: some View {
    Group {
      EmealCardView(
        amount: 13.37,
        actualAmount: 15,
        lastTransaction: 3.5,
        lastScan: Date()
      )

      EmealCardView(
        amount: 13.37,
        actualAmount: 13.37,
        lastTransaction: 3.5,
        lastScan: Date()
      )
    }
    .previewLayout(.sizeThatFits)
    .padding()
  }
}
