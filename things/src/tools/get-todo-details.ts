import { getTodoDetails } from "swift:../../swift/things";

type Input = {
  /** The todo ID to get full details for */
  todoId: string;
};

export default async function ({ todoId }: Input) {
  return await getTodoDetails(todoId);
}
