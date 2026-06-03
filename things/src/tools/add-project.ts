import { addProject } from "../write";

type Input = {
  /** Title of the project */
  title: string;
  /** Notes for the project */
  notes?: string;
  /** When to schedule: "today", "tomorrow", "evening", "anytime", "someday", or a date "YYYY-MM-DD" */
  when?: string;
  /** Deadline in YYYY-MM-DD format */
  deadline?: string;
  /** Comma-separated tag names */
  tags?: string;
  /** Area UUID to add the project into */
  areaId?: string;
  /** Area name (alternative to areaId) */
  area?: string;
  /** Newline-separated to-do titles to create inside the project */
  todos?: string;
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
  await addProject(input);
  return { success: true };
}
