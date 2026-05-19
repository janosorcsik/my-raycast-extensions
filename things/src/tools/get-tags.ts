import { getTags } from "swift:../../swift/things";

export default async function tool() {
  const tags = await getTags();
  return tags;
}
