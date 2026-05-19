import { getTodosDetails } from "swift:../../swift/things";

export type Input = {
  /** Array of todo UUIDs to fetch full details for */
  todoIds: string[];
};

export default async function tool(input: Input) {
  const todos = await getTodosDetails(input.todoIds);
  return todos;
}
