import { addProject } from "../write";

type Input = {
  /** The title of the project */
  title: string;
  /** Notes (Markdown supported) */
  notes?: string;
  /** When to schedule: today, tomorrow, evening, anytime, someday, or a YYYY-MM-DD date */
  when?: string;
  /** Deadline in YYYY-MM-DD format */
  deadline?: string;
  /** Comma-separated tag names */
  tags?: string;
  /** Area ID to place the project in */
  "area-id"?: string;
  /** Newline-separated to-do titles to create inside the project */
  "to-dos"?: string;
};

export default async function (input: Input) {
  return await addProject(input);
}
