import { setTodoProperty } from "../write";
import { TodoPropertyKey } from "../types";

export type Input = {
  /** UUID of the todo to update */
  todoId: string;
  /**
   * Property to set. One of: name, notes, status, tagNames, dueDate, activationDate,
   * completionDate, cancellationDate.
   */
  key: TodoPropertyKey;
  /**
   * Value to set. When key is "status", must be one of: "open", "completed", "canceled".
   */
  value: string;
};

export default async function tool(input: Input) {
  await setTodoProperty(input.todoId, input.key, input.value);
  return { success: true };
}
