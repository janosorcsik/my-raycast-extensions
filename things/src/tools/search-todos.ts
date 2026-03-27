import { searchTodos } from "swift:../../swift/things";

type Input = {
  /** Search query — matches against todo title and notes */
  query: string;
};

export default async function ({ query }: Input) {
  return await searchTodos(query);
}
