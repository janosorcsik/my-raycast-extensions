import { exec } from 'child_process';
import { promisify } from 'util';

import { getPreferenceValues } from '@raycast/api';
import { runAppleScript } from '@raycast/utils';
import { AddTodoParams, UpdateTodoParams, AddProjectParams, UpdateProjectParams, JsonItem } from './types';

const preferences = getPreferenceValues<Preferences>();

// ============================================
// JXA execution
// ============================================

async function jxa(script: string) {
  const result = await runAppleScript(`(function(){${script}})()`, {
    humanReadableOutput: false,
    language: 'JavaScript',
    timeout: 60 * 1000,
  });

  if (!result) return;
  return JSON.parse(result.replace(/:\s*undefined/g, ': null'));
}

// ============================================
// URL scheme
// ============================================

const asyncExec = promisify(exec);

async function openThingsURL(url: string) {
  await asyncExec(`open -g "${url}"`);
}

function qs(params: Record<string, unknown>): string {
  return Object.entries(params)
    .filter(([, v]) => v != null && v !== '')
    .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(String(v))}`)
    .join('&');
}

// ============================================
// Todos
// ============================================

export async function addTodo(params: AddTodoParams) {
  await openThingsURL(`things:///add?${qs(params)}`);
}

export async function updateTodo(id: string, params: UpdateTodoParams) {
  const { authToken } = preferences;
  if (!authToken) throw new Error('unauthorized');
  await openThingsURL(`things:///update?${qs({ 'auth-token': authToken, id, ...params })}`);
}

export async function deleteTodo(todoId: string) {
  await jxa(`
    const things = Application('${preferences.thingsAppIdentifier}');
    things.delete(things.toDos.byId('${todoId}'));
  `);
}

export async function setTodoProperty(todoId: string, key: string, value: string) {
  await jxa(`
    const things = Application('${preferences.thingsAppIdentifier}');
    things.toDos.byId('${todoId}').${key} = '${value}';
  `);
}

// ============================================
// Projects
// ============================================

export async function addProject(params: AddProjectParams) {
  await openThingsURL(`things:///add-project?${qs(params)}`);
}

export async function updateProject(id: string, params: UpdateProjectParams) {
  const { authToken } = preferences;
  if (!authToken) throw new Error('unauthorized');
  await openThingsURL(`things:///update-project?${qs({ 'auth-token': authToken, id, ...params })}`);
}

export async function deleteProject(projectId: string) {
  await jxa(`
    const things = Application('${preferences.thingsAppIdentifier}');
    things.delete(things.projects.byId('${projectId}'));
  `);
}

// ============================================
// JSON (batch create/update via things:///json)
// ============================================

export async function addJson(items: JsonItem[]) {
  const { authToken } = preferences;
  const data = encodeURIComponent(JSON.stringify(items));
  const token = authToken ? `&auth-token=${encodeURIComponent(authToken)}` : '';
  await openThingsURL(`things:///json?data=${data}${token}`);
}
