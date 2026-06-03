import { searchChats } from "swift:../../swift/imessage";

export type Input = {
  /**
   * The name or partial name to search for.
   * Can be a contact name (e.g. "John") or a group chat name.
   * Phone numbers are only matched if they are saved in the user's Contacts.
   * Pass an empty string to return all recent group chats and phone-based conversations.
   */
  searchTerm: string;
};

/**
 * Finds iMessage and SMS conversations matching the given search term.
 * Searches contact names and group chat names.
 * Use the returned `chatIdentifier` with `search-latest-messages` to read messages.
 */
export default async function (input: Input): Promise<unknown[] | string> {
  try {
    const chats = await searchChats(input.searchTerm);

    if (chats.length === 0) {
      return "No contacts were found.";
    }

    return chats;
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    if (message.toLowerCase().includes("database")) {
      return "Cannot access iMessage database. Please grant Full Disk Access to Raycast in System Settings → Privacy & Security → Full Disk Access.";
    }
    if (message.toLowerCase().includes("contacts")) {
      return "Cannot access Contacts. Please grant Contacts permission to Raycast in System Settings → Privacy & Security → Contacts.";
    }
    return `Error: ${message}`;
  }
}
