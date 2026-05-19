import { getAreas } from "swift:../../swift/things";

export default async function tool() {
  const areas = await getAreas();
  return areas;
}
