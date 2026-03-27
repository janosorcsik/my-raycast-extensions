import { Tool } from "@raycast/api";
import { deleteTodo } from "../write";
import { getTodoDetails } from "swift:../../swift/things";

type Input = {
  /** The to-do id to delete */
  todoId: string;
};

export default async function ({ todoId }: Input) {
  return await deleteTodo(todoId);
}

export const confirmation: Tool.Confirmation<Input> = async ({ todoId }: Input) => {
  const todo = await getTodoDetails(todoId);

  return {
    message: `Are you sure you want to delete the to-do?`,
    info: [{ name: "To-Do", value: todo?.name ?? undefined }],
  };
};
