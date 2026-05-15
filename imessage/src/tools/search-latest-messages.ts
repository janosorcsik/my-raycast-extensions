import { searchMessages } from "swift:../../swift/imessage";

type Input = {
  /**
   * Optional text to filter messages by content or sender name.
   * Omit this parameter (or leave it empty) to retrieve the latest messages without any filtering.
   * Only provide a value when the user explicitly wants to find messages containing specific words or from a specific person.
   */
  searchText?: string;
  /**
   * Optional chat identifier to scope results to a specific conversation.
   * Use the search-chats tool first to obtain the correct chat_identifier.
   * Omit to search across all recent conversations.
   */
  chatIdentifier?: string;
  /**
   * Optional ISO 8601 date string (e.g. "2024-03-15T10:30:00.000Z") used as a cursor for pagination.
   * When provided, only messages sent BEFORE this date are returned.
   * To load older messages, call this tool again with the `date` of the oldest message from the previous response.
   * Omit to retrieve the most recent messages.
   */
  before?: string;
};

export default async function (input: Input) {
  try {
    const messages = await searchMessages(input.searchText || null, input.chatIdentifier || null, input.before || null);

    if (messages.length === 0) {
      return "No messages were found.";
    }

    return messages;
  } catch (error) {
    if (error instanceof Error && error.message.includes("database")) {
      return "The user can't access the chat database";
    }

    return "An error occurred while searching for messages";
  }
}
