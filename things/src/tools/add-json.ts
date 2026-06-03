import { addJson } from "../write";

export type Input = {
  /**
   * A JSON array string containing Things JSON items (todos and/or projects).
   * Accepted as a raw string to avoid Raycast array serialization limitations.
   *
   * Example:
   * '[{"type":"to-do","attributes":{"title":"Buy milk"}}]'
   *
   * IMPORTANT: This operation is fire-and-forget. There is no success/error callback.
   * Verify results by querying the database after the call.
   */
  jsonData: string;
};

export default async function tool(input: Input) {
  // Validate that jsonData is a JSON array before passing to Things
  let parsed: unknown;
  try {
    parsed = JSON.parse(input.jsonData);
  } catch {
    throw new Error("jsonData must be valid JSON.");
  }

  if (!Array.isArray(parsed)) {
    throw new Error("jsonData must be a JSON array.");
  }

  await addJson(input.jsonData);
  return { success: true };
}
