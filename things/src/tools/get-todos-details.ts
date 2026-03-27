import { getTodosDetails } from "swift:../../swift/things";

type Input = {
  /** Comma-separated list of todo IDs to get full details for in a single batch call */
  todoIds: string;
};

export default async function ({ todoIds }: Input) {
  return await getTodosDetails(todoIds.split(",").map((id) => id.trim()));
}
