//
//  SignCatalog.swift
//  NailVitals
//
//  What the app says about each sign outside a result: its symbol, its
//  one-line description for Browse, whether it's measured yet, and the
//  plain-words explanation on its page. A sign only shows results once it
//  has passed its accuracy test (SignAvailability).
//
//  Plain values, so Tools/signs-harness can test them.
//

import Foundation

nonisolated extension NailSign {
    /// SF Symbol for the sign's label and tile.
    var symbol: String {
        switch self {
        case .clubbing: return "hand.point.up.left.fill"
        case .spoonNails: return "circle.bottomhalf.filled"
        case .pallor: return "drop.fill"
        case .cyanosis: return "drop.halffull"
        case .tipBands: return "hand.raised.fingers.spread.fill"
        case .refill: return "waveform.path.ecg"
        case .schamroth: return "rhombus.fill"
        }
    }

    /// Where the sign stands in the app.
    enum Status: Equatable { case measured, beta, inTesting }

    var status: Status {
        if SignAvailability.enabled.contains(self) { return .measured }
        switch self {
        case .tipBands, .schamroth: return .beta
        default: return .inTesting
        }
    }

    var statusText: String {
        switch status {
        case .measured: return "Measured"
        case .beta: return "Beta"
        case .inTesting: return "In testing"
        }
    }

    /// One line for its Browse tile and search.
    var summary: String {
        switch self {
        case .clubbing: return "The fingertip's shape, from side photos"
        case .spoonNails: return "A nail that curves inward like a spoon"
        case .pallor: return "Nail beds paler than your normal"
        case .cyanosis: return "A bluish tint to the nail beds"
        case .tipBands: return "Terry's and half-and-half patterns"
        case .refill: return "How fast the pink returns after a press"
        case .schamroth: return "The gap between two nails held back to back"
        }
    }

    /// The explanation on its page.
    var about: String {
        switch self {
        case .clubbing:
            return "Clubbing is a swelling of the fingertip that fills in the small dip where the nail meets the skin. It can go with lung, heart or liver conditions, and it's usually judged by eye. Nail Vitals measures three signs from side photos of your index finger, and 2 of the 3 must be past their published limits before it suggests talking to a doctor."
        case .spoonNails:
            return "In spoon nails (koilonychia) the nail curves inward instead of outward, enough to hold a drop of water. They can go with iron deficiency, and they're normal in young children. The app will measure the curve from the same side photos once its accuracy test passes."
        case .pallor:
            return "Nail beds that are paler than usual can come from anemia (low red blood cells), cold hands or bright light. The app will compare your nail-bed color with your own normal, using the nail's white tip as a reference, once its accuracy test passes. It will never give a hemoglobin number."
        case .cyanosis:
            return "A bluish tint to the nail beds can mean the blood is carrying less oxygen. If it's new, or you're short of breath, confused or have chest pain, call 911. A phone can't replace a pulse oximeter, and this sign is tested only on simulations, so it stays switched off until its accuracy test passes."
        case .tipBands:
            return "Terry's nails are pale with a darker band at the tip; half-and-half nails are pale near the cuticle and darker at the tip. Both have been linked to liver, heart and kidney conditions and to normal aging. The beta test reads the pattern from a photo of your nails from above. It doesn't affect your assessment."
        case .refill:
            return "Capillary refill time is how long the pink takes to come back after you press a nail and let go. Under 2 seconds is the usual rule, and cold hands slow it down. The app will time it from a short clip once its accuracy test passes."
        case .schamroth:
            return "When the backs of the two index fingertips are pressed together, nail to nail, a small diamond-shaped gap normally shows between them. Clubbing can close it. The beta test looks for the gap in a photo. It doesn't affect your assessment."
        }
    }

    /// What appears on its page while it isn't measured yet.
    var statusDetail: String {
        switch status {
        case .measured: return "Measured in every assessment."
        case .beta: return "A beta test you can try. It's still being checked for accuracy and doesn't affect your assessment."
        case .inTesting: return "Not measured yet. Each sign has to pass a written accuracy test before the app shows it."
        }
    }
}
