import { searchTodos } from "swift:../../swift/things";

export type Input = {
  /** Search query — matches against todo titles and notes */
  query: string;
};

export default async function tool(input: Input) {
  const todos = await searchTodos(input.query);
  return todos;
}
