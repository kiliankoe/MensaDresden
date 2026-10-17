import Foundation

enum LoadingResult<T> {
  case loading

  case success(T)
  case failure(Error)

  init(from result: Result<T, Error>) {
    switch result {
    case .failure(let error):
      self = .failure(error)
    case .success(let value):
      self = .success(value)
    }
  }
}
