import { getTodosDetails } from "swift:../../swift/things";

export type Input = {
  /** Comma-separated list of todo UUIDs to fetch full details for */
  todoIds: string;
};

export default async function tool(input: Input) {
  const ids = input.todoIds
    .split(",")
    .map((id) => id.trim())
    .filter(Boolean);
  const todos = await getTodosDetails(ids);
  return todos;
}
