import { getPreferenceValues } from "@raycast/api";
import { runAppleScript } from "@raycast/utils";
import { AddTodoParams, AddProjectParams, UpdateTodoParams, UpdateProjectParams, TodoPropertyKey } from "./types";

interface Preferences {
  authToken?: string;
}


function missingAuthTokenError(subject: string): Error {
  return new Error(
    `An auth token is required to update ${subject}. ` +
      "Configure it in extension preferences. " +
      "Get it from Things → Settings → General → Enable Things URLs → Manage.",
  );
}

/**
 * Serializes an object to a Things URL scheme query string.
 * - Filters out null/undefined and empty string values
 * - URL-encodes keys and values
 * - Booleans become "true"/"false" strings (false is NOT filtered out)
 */
function qs(params: object): string {
  const parts: string[] = [];
  for (const [key, value] of Object.entries(params) as [string, unknown][]) {
    if (value === null || value === undefined || value === "") continue;
    const encodedKey = encodeURIComponent(key);
    const encodedValue = encodeURIComponent(String(value));
    parts.push(`${encodedKey}=${encodedValue}`);
  }
  return parts.join("&");
}

/**
 * Opens a Things URL scheme in the background (no focus steal).
 */
async function openThingsUrl(url: string): Promise<void> {
  await runAppleScript(`do shell script "open -g '${url.replace(/'/g, "%27")}'"`, {
    timeout: 10000,
  });
}

// ─── Todo write operations ────────────────────────────────────────────────────

/**
 * Creates a new todo via the Things URL scheme.
 * Does not require an auth token.
 */
export async function addTodo(params: AddTodoParams): Promise<void> {
  const query = qs(params);
  await openThingsUrl(`things:///add?${query}`);
}

/**
 * Updates an existing todo via the Things URL scheme.
 * Requires an auth token configured in extension preferences.
 */
export async function updateTodo(params: UpdateTodoParams): Promise<void> {
  const prefs = getPreferenceValues<Preferences>();
  if (!prefs.authToken) {
    throw missingAuthTokenError("todos");
  }
  const query = qs({ ...params, "auth-token": prefs.authToken });
  await openThingsUrl(`things:///update?${query}`);
}

/**
 * Deletes a todo via JXA.
 * Does not require an auth token.
 */
export async function deleteTodo(todoId: string): Promise<void> {
  await runAppleScript(
    `
    var things = Application("Things 3");
    var todo = things.toDos.byId("${todoId.replace(/"/g, '\\"')}");
    things.delete(todo);
    `,
    { language: "JavaScript" },
  );
}

/**
 * Sets a specific property on a todo via JXA.
 * Does not require an auth token.
 */
export async function setTodoProperty(todoId: string, key: TodoPropertyKey, value: string): Promise<void> {
  const safeId = todoId.replace(/"/g, '\\"');

  let valueExpr: string;
  if (key === "dueDate" || key === "activationDate" || key === "completionDate" || key === "cancellationDate") {
    // Things 3 JXA requires Date objects for date properties; plain strings crash
    valueExpr = `new Date(${JSON.stringify(value)})`;
  } else {
    // name, notes, status, tagNames all accept plain strings
    valueExpr = JSON.stringify(value);
  }

  await runAppleScript(
    `
    var things = Application("Things 3");
    var todo = things.toDos.byId("${safeId}");
    todo.${key} = ${valueExpr};
    `,
    { language: "JavaScript" },
  );
}

// ─── Project write operations ─────────────────────────────────────────────────

/**
 * Creates a new project via the Things URL scheme.
 * Does not require an auth token.
 */
export async function addProject(params: AddProjectParams): Promise<void> {
  const query = qs(params);
  await openThingsUrl(`things:///add-project?${query}`);
}

/**
 * Updates an existing project via the Things URL scheme.
 * Requires an auth token configured in extension preferences.
 */
export async function updateProject(projectId: string, params: Omit<UpdateProjectParams, "id">): Promise<void> {
  const prefs = getPreferenceValues<Preferences>();
  if (!prefs.authToken) {
    throw missingAuthTokenError("projects");
  }
  const query = qs({ id: projectId, ...params, "auth-token": prefs.authToken });
  await openThingsUrl(`things:///update-project?${query}`);
}

/**
 * Deletes a project via JXA.
 * Does not require an auth token.
 */
export async function deleteProject(projectId: string): Promise<void> {
  await runAppleScript(
    `
    var things = Application("Things 3");
    var project = things.projects.byId("${projectId.replace(/"/g, '\\"')}");
    things.delete(project);
    `,
    { language: "JavaScript" },
  );
}

// ─── Batch JSON URL scheme ────────────────────────────────────────────────────

/**
 * Batch create/update todos and projects via the Things JSON URL scheme.
 * Auth token is optional for creates; required for updates.
 *
 * IMPORTANT: This is fire-and-forget. There is no success/error callback.
 * Verify results by querying the database after the call.
 *
 * Auth token is required for all operations (both creates and updates).
 *
 * @param jsonData - A JSON array string of Things JSON items
 */
export async function addJson(jsonData: string): Promise<void> {
  const prefs = getPreferenceValues<Preferences>();
  if (!prefs.authToken) {
    throw missingAuthTokenError("todos and projects");
  }
  const url = `things:///json?data=${encodeURIComponent(jsonData)}&auth-token=${encodeURIComponent(prefs.authToken)}`;
  await openThingsUrl(url);
}
