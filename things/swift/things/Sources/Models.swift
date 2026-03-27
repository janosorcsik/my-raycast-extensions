import Foundation

struct TodoSummary: Codable {
  let id: String
  let name: String
  let dueDate: String?
  let dueDateIsRecurring: Bool?
  let activationDate: String?
  let projectName: String?
  let areaName: String?
}

struct ChecklistItem: Codable {
  let id: String
  let title: String
  let completed: Bool
}

struct TodoDetails: Codable {
  let id: String
  let name: String
  let status: String
  let tags: String
  let dueDate: String?
  let dueDateIsRecurring: Bool?
  let activationDate: String?
  let isRecurring: Bool
  let projectId: String?
  let projectName: String?
  let areaId: String?
  let areaName: String?
  let notes: String
  let checklistItems: [ChecklistItem]
}

struct ProjectSummary: Codable {
  let id: String
  let name: String
  let status: String
}

struct ProjectDetails: Codable {
  let id: String
  let name: String
  let status: String
  let notes: String
  let tags: String
  let dueDate: String?
  let activationDate: String?
  let areaId: String?
  let areaName: String?
  let todoCount: Int
}

struct AreaSummary: Codable {
  let id: String
  let name: String
}

struct AreaDetails: Codable {
  let id: String
  let name: String
  let tags: String
  let projectCount: Int
  let todoCount: Int
}

struct SQLTodoSummaryRow {
  let id: String
  let title: String
  let startDate: Int64?
  let deadline: Int64?
  let nextInstanceStartDate: Int64?
  let recurrenceRule: String?
  let projectName: String?
  let areaName: String?
}

struct SQLTodoDetailRow {
  let id: String
  let title: String
  let status: Int64
  let startDate: Int64?
  let deadline: Int64?
  let nextInstanceStartDate: Int64?
  let isRecurring: Bool
  let recurrenceRule: String?
  let tags: String?
  let projectId: String?
  let projectName: String?
  let areaId: String?
  let areaName: String?
  let notes: String?
  let task: String?
}

struct SQLChecklistRow {
  let id: String
  let title: String
  let status: Int64
  let task: String?
}

struct SQLProjectDetailRow {
  let id: String
  let name: String
  let status: Int64
  let notes: String?
  let tags: String?
  let startDate: Int64?
  let deadline: Int64?
  let areaId: String?
  let areaName: String?
  let todoCount: Int64
}

struct SQLAreaDetailRow {
  let id: String
  let name: String
  let tags: String?
  let projectCount: Int64
  let todoCount: Int64
}
