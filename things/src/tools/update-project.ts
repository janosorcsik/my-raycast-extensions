import { updateProject } from "../write";
import { UpdateProjectParams } from "../types";

export type Input = UpdateProjectParams;

export default async function tool(input: Input) {
  await updateProject(input);
  return { success: true };
}
