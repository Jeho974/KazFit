import SwiftUI

@main
struct KazFitApp: App {
    private let emplacement: Emplacement = {
        #if DEBUG
        if let e = Essai.emplacement() { return e }
        #endif
        return .normal
    }()
    var body: some Scene {
        WindowGroup { Racine(emplacement: emplacement) }
    }
}
