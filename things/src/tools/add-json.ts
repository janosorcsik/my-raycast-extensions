import { addJson } from '../write';

type Input = {
  /**
   * JSON string — array of Things items to create or update in a single atomic call.
   *
   * Each element is a to-do or project object with these fields:
   *   type: "to-do" | "project"
   *   operation: "create" (default) | "update"
   *   id: string (required for update)
   *   attributes: object with title, notes, when, deadline, tags (array), etc.
   *
   * Projects support a nested "items" array (create only) containing to-do and heading objects:
   *   { type: "heading", attributes: { title: string } }
   *   { type: "to-do", attributes: { title: string, ... } }
   *
   * Example — project with heading and to-dos:
   * [{"type":"project","attributes":{"title":"My Project","items":[{"type":"heading","attributes":{"title":"Phase 1"}},{"type":"to-do","attributes":{"title":"First task"}}]}}]
   *
   * Example — update existing to-do:
   * [{"type":"to-do","operation":"update","id":"<id>","attributes":{"deadline":"2025-12-31"}}]
   *
   * Example — batch create to-dos with tags:
   * [{"type":"to-do","attributes":{"title":"Task A","tags":["work","urgent"]}},{"type":"to-do","attributes":{"title":"Task B","tags":["work"]}}]
   */
  items: string;
};

export default async function (input: Input) {
  let parsed: unknown;
  try {
    parsed = JSON.parse(input.items);
  } catch {
    return { error: 'Invalid JSON', message: 'The items field must be a valid JSON string.' };
  }
  if (!Array.isArray(parsed)) {
    return { error: 'Invalid input', message: 'The items JSON must be an array.' };
  }
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  return await addJson(parsed as any[]);
}
