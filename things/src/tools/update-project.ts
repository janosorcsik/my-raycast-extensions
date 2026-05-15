import { updateProject } from "../write";

type Input = {
  /** The project ID to update */
  projectId: string;
  /** New title */
  title?: string;
  /** Replace notes */
  notes?: string;
  /** Prepend text to notes */
  "prepend-notes"?: string;
  /** Append text to notes */
  "append-notes"?: string;
  /** Reschedule: today, tomorrow, evening, anytime, someday, or YYYY-MM-DD date */
  when?: string;
  /** Deadline in YYYY-MM-DD format, or empty string to remove */
  deadline?: string;
  /** Replace tags (comma-separated) */
  tags?: string;
  /** Add tags (comma-separated) without removing existing */
  "add-tags"?: string;
  /** Move to area by ID */
  "area-id"?: string;
  /** Mark as completed */
  completed?: boolean;
  /** Mark as canceled */
  canceled?: boolean;
};

export default async function ({ projectId, ...params }: Input) {
  try {
    return await updateProject(projectId, params);
  } catch (error) {
    if (error instanceof Error && error.message === "unauthorized") {
      return {
        error: "No token provided",
        message:
          "Add your Things token in the extension settings. go to Things → Settings → General → Enable Things URLs → Manage",
      };
    }
    throw error;
  }
}
