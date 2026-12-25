import Foundation
@testable import StudyKit

/// An ISO instant in a test.
func at(_ iso: String) -> Date { Instant.parse(iso)! }
