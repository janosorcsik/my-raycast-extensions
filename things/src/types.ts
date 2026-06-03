// ─── URL Scheme parameter types ───────────────────────────────────────────────

export interface AddTodoParams {
  title: string;
  notes?: string;
  when?: string; // "today", "tomorrow", "evening", "anytime", "someday", or a date "YYYY-MM-DD"
  deadline?: string; // "YYYY-MM-DD"
  tags?: string; // comma-separated tag names
  checklistItems?: string; // "\n"-separated checklist item titles
  listId?: string; // project or area uuid
  list?: string; // project or area name (alternative to listId)
  heading?: string; // heading title within a project
  completed?: boolean;
  canceled?: boolean;
  creationDate?: string; // ISO 8601
  completionDate?: string; // ISO 8601
}

export interface UpdateTodoParams {
  id: string; // required — uuid of the todo to update
  title?: string;
  notes?: string;
  prepend?: string; // prepend to existing notes
  append?: string; // append to existing notes
  when?: string;
  deadline?: string;
  tags?: string; // comma-separated; replaces existing tags
  addTags?: string; // comma-separated; adds to existing tags
  checklistItems?: string; // "\n"-separated; replaces existing checklist
  prependChecklistItems?: string;
  appendChecklistItems?: string;
  listId?: string;
  list?: string;
  heading?: string;
  completed?: boolean;
  canceled?: boolean;
  creationDate?: string;
  completionDate?: string;
}

export interface AddProjectParams {
  title: string;
  notes?: string;
  when?: string;
  deadline?: string;
  tags?: string;
  areaId?: string;
  area?: string;
  todos?: string; // "\n"-separated todo titles to create inside the project
  completed?: boolean;
  canceled?: boolean;
  creationDate?: string;
  completionDate?: string;
}

export interface UpdateProjectParams {
  id: string; // required — uuid of the project to update
  title?: string;
  notes?: string;
  prepend?: string;
  append?: string;
  when?: string;
  deadline?: string;
  tags?: string;
  addTags?: string;
  areaId?: string;
  area?: string;
  completed?: boolean;
  canceled?: boolean;
  creationDate?: string;
  completionDate?: string;
}

// ─── JXA property key union ───────────────────────────────────────────────────

/**
 * Allowed property keys for the set-todo-property tool.
 * Constrained to prevent the AI from passing arbitrary property names.
 */
export type TodoPropertyKey =
  | "name"
  | "notes"
  | "status"
  | "tagNames"
  | "dueDate"
  | "activationDate"
  | "completionDate"
  | "cancellationDate";
