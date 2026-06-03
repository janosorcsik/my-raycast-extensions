import { addTodo } from "../write";

type Input = {
  /** Title of the to-do */
  title: string;
  /** Notes for the to-do */
  notes?: string;
  /** When to schedule: "today", "tomorrow", "evening", "anytime", "someday", or a date "YYYY-MM-DD". Omit entirely when adding to Inbox — do not pass "anytime" for Inbox items. */
  when?: string;
  /** Deadline in YYYY-MM-DD format */
  deadline?: string;
  /** Comma-separated tag names */
  tags?: string;
  /** Newline-separated checklist item titles */
  checklistItems?: string;
  /** Project or area UUID to add the to-do into */
  listId?: string;
  /** Project or area name (alternative to listId). Always pass "Inbox" when the to-do should go to the Inbox. */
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
  await addTodo(input);
  return { success: true };
}
