import SwiftUI
import StudyKit

/// Slides, readings and recordings Blackboard has for this session.
struct BlackboardSection: View {
    @Environment(AppModel.self) private var model
    let session: SessionWithPrep
    var body: some View { EmptyView() }
}
