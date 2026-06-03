import { getTodos } from "swift:../../swift/things";

export type Input = {
  /**
   * Optional list name to filter by. One of: "inbox", "today", "anytime", "upcoming", "someday".
   * Mutually exclusive with projectId and areaId.
   */
  listName?: string;
  /**
   * Optional project UUID to filter todos by project.
   * Mutually exclusive with listName and areaId.
   */
  projectId?: string;
  /**
   * Optional area UUID to filter todos directly in an area (not via project).
   * Mutually exclusive with listName and projectId.
   */
  areaId?: string;
};

const VALID_LIST_NAMES = ["inbox", "today", "anytime", "upcoming", "someday"] as const;

export default async function tool(input: Input) {
  if (input.listName !== undefined && !VALID_LIST_NAMES.includes(input.listName as (typeof VALID_LIST_NAMES)[number])) {
    throw new Error(`Invalid listName: "${input.listName}". Must be one of: ${VALID_LIST_NAMES.join(", ")}.`);
  }
  const todos = await getTodos(input.listName || null, input.projectId || null, input.areaId || null);
  return todos;
}
