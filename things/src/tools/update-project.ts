import { updateProject } from "../write";

type Input = {
  /** UUID of the project to update */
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
  /** Move to area by UUID */
  areaId?: string;
  /** Move to area by name */
  area?: string;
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
  const { id, ...params } = input;
  await updateProject(id, params);
  return { success: true };
}
