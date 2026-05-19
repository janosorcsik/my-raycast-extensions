import { Tool } from "@raycast/api";
import { getTodoDetails } from "swift:../../swift/things";
import { deleteTodo } from "../write";

export type Input = {
  /** UUID of the todo to delete */
  todoId: string;
};

/**
 * Confirmation dialog shown before deleting a todo.
 * Fetches the todo name from the database to show in the confirmation.
 */
export const confirmation: Tool.Confirmation<Input> = async ({ todoId }) => {
  const todo = await getTodoDetails(todoId);
  return {
    message: "Are you sure you want to delete the to-do?",
    info: [{ name: "To-Do", value: todo?.name ?? undefined }],
  };
};

export default async function tool(input: Input) {
  await deleteTodo(input.todoId);
  return { success: true };
}
