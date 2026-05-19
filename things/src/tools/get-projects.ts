import { getProjects } from "swift:../../swift/things";

export default async function tool() {
  const projects = await getProjects();
  return projects;
}
