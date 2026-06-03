import { searchMessages } from "swift:../../swift/imessage";

export type Input = {
  /**
   * Optional text to filter messages by. Matches against message text and sender name.
   * Leave empty to fetch the most recent messages without filtering.
   */
  searchText?: string;
  /**
   * Scope results to a specific conversation.
   * Use the `chatIdentifier` from `search-chats` to get this value.
   */
  chatIdentifier?: string;
  /**
   * ISO 8601 cursor for pagination. To load older messages, pass the `date` of
   * the first (oldest) message in the previous response — that is, the message
   * at index 0, since results are returned oldest-first.
   */
  before?: string;
};

/**
 * Fetches up to 50 messages from iMessage/SMS, returned in chronological order (oldest first, newest last).
 * Optionally scoped to a specific chat and/or filtered by text.
 * Use `before` for cursor-based pagination to load older messages.
 */
export default async function (input: Input): Promise<unknown[] | string> {
  try {
    const messages = await searchMessages(input.searchText || null, input.chatIdentifier || null, input.before || null);

    if (messages.length === 0) {
      return "No messages were found.";
    }

    return messages;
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
