import { addTodo } from "../write";

type Input = {
  /** The title of the to-do */
  title: string;
  /** Notes (Markdown supported) */
  notes?: string;
  /** When to schedule: today, tomorrow, evening, anytime, someday, or a YYYY-MM-DD date */
  when?: string;
  /** Deadline in YYYY-MM-DD format */
  deadline?: string;
  /** Comma-separated tag names */
  tags?: string;
  /** Checklist items separated by newlines */
  "checklist-items"?: string;
  /** Project or area ID to add the to-do into */
  "list-id"?: string;
  /** Heading ID within a project */
  "heading-id"?: string;
};

export default async function (input: Input) {
  return await addTodo(input);
}
