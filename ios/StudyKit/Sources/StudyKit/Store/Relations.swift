import Foundation

/// The live database's foreign keys, so a delete removes the same rows here as it does there.
enum Relations {
    /// parent table → (child table, column, whether the child row goes too; otherwise its column is cleared)
    static let children: [String: [(table: String, column: String, cascades: Bool)]] = {
        var out: [String: [(String, String, Bool)]] = [:]
        for entry in """
        accounts<starling_hidden_spaces.account_id:c accounts<starling_space_snapshots.account_id:c accounts<transactions.account_id:c
        bible_studies<bible_study_sessions.study_id:c bible_study_sessions<bible_passage_notes.session_id:n bible_study_sessions<bible_session_questions.session_id:c
        bible_topics<bible_topic_passages.topic_id:c daily_goal_habits<daily_goal_habit_completions.habit_id:c daily_goal_habits<habit_step_checks.habit_id:c
        daily_goal_habits<habit_steps.habit_id:c habit_steps<habit_step_checks.step_id:c interactions<follow_ups.interaction_id:n interactions<interaction_people.interaction_id:c
        link_folders<quick_links.folder_id:n modules<education_tasks.module_id:n modules<tasks.module_id:c modules<topics.module_id:c
        people<follow_ups.person_id:c people<instagram_follows.person_id:n people<interaction_people.person_id:c perplexity_links<task_research_links.perplexity_link_id:c
        places<interactions.place_id:n prompts<task_research_links.prompt_id:c routines<routine_instances.routine_id:n routines<routine_items.routine_id:c
        tasks<task_research_links.task_id:c tasks<time_logs.task_id:c todo_lists<todos.list_id:n todos<todos.parent_id:c todos<workspace_link_todos.todo_id:c
        workspace_links<workspace_link_todos.workspace_link_id:c workspaces<bb_courses.workspace_id:n workspaces<time_sessions.workspace_id:c workspaces<todos.workspace_id:n
        workspaces<workspace_links.workspace_id:c workspaces<workspace_notes.workspace_id:c workspaces<workspace_sessions.workspace_id:c workspaces<workspace_time_logs.workspace_id:c
        years<modules.year_id:c
        """.split(whereSeparator: \.isWhitespace) {
            let p = entry.split(whereSeparator: { "<.:".contains($0) }).map(String.init)
            out[p[0], default: []].append((p[1], p[2], p[3] == "c"))
        }
        return out
    }()
}
