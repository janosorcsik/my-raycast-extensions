import { getTodoDetails } from "swift:../../swift/things";

export type Input = {
  /** UUID of the todo to fetch */
  todoId: string;
};

export default async function tool(input: Input) {
  const todo = await getTodoDetails(input.todoId);
  if (!todo) {
    throw new Error(`Todo not found: ${input.todoId}`);
  }
  return todo;
}
