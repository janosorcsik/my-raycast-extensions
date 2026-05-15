import { getTodos } from "swift:../../swift/things";

type Input = {
  /** Filter by list: inbox, today, anytime, someday, or upcoming */
  listName?: string;
  /** Filter by project ID — get all todos under this project */
  projectId?: string;
  /** Filter by area ID — get all todos directly under this area (not via project) */
  areaId?: string;
};

export default async function (input: Input) {
  return await getTodos(input.listName || null, input.projectId || null, input.areaId || null);
}
