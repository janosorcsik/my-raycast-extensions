import { updateTodo } from "../write";

type Input = {
  /** UUID of the to-do to update */
  id: string;
  /** New title */
  title?: string;
  /** Replace notes */
  notes?: string;
  /** Prepend text to existing notes */
  prepend?: string;
  /** Append text to existing notes */
  append?: string;
  /** Reschedule: "today", "tomorrow", "evening", "anytime", "someday", or a date "YYYY-MM-DD" */
  when?: string;
  /** Deadline in YYYY-MM-DD format */
  deadline?: string;
  /** Comma-separated tags — replaces existing tags */
  tags?: string;
  /** Comma-separated tags to add without removing existing */
  addTags?: string;
  /** Newline-separated checklist items — replaces existing checklist */
  checklistItems?: string;
  /** Newline-separated checklist items to prepend */
  prependChecklistItems?: string;
  /** Newline-separated checklist items to append */
  appendChecklistItems?: string;
  /** Move to project or area by UUID */
  listId?: string;
  /** Move to project or area by name */
  list?: string;
  /** Heading title within a project */
  heading?: string;
  /** Mark as completed */
  completed?: boolean;
  /** Mark as canceled */
  canceled?: boolean;
  /** Creation date in ISO 8601 format */
  creationDate?: string;
  /** Completion date in ISO 8601 format */
  completionDate?: string;
};

export default async function tool(input: Input) {
  await updateTodo(input);
  return { success: true };
}
