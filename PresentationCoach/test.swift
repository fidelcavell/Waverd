import SwiftUI
let arr = [1, 2, 3]
let view = ForEach(arr.enumerated(), id: \.element) { index, item in
    Text("\(item)")
}
