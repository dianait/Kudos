//
//  View+ConfettiCannon.swift
//
//  Created by Abdullah Alhaider on 24/03/2022.
//

import SwiftUI

extension View {
    /// Runs a confetti burst every time `counter` changes.
    func confettiCannon(counter: Binding<Int>) -> some View {
        ZStack {
            self
            ConfettiCannon(counter: counter)
        }
    }
}
