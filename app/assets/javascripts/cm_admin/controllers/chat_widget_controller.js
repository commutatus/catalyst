import { Controller } from "@hotwired/stimulus";
import { createConsumer } from "@rails/actioncable";

let consumer;

export default class extends Controller {
  static targets = ["messages", "input", "files", "submit", "badge"];

  connect() {
    this.markRead = this.markRead.bind(this);
    document.addEventListener("visibilitychange", this.markRead);
    if (!this.element.dataset.unreadStream) return;

    consumer ||= createConsumer();
    this.unreadSubscription = consumer.subscriptions.create(
      { channel: "CmAdmin::CtBotUnreadChannel", stream: this.element.dataset.unreadStream },
      { received: ({ count }) => this.setBadge(count) }
    );
  }

  disconnect() {
    document.removeEventListener("visibilitychange", this.markRead);
    this.unreadSubscription?.unsubscribe();
  }

  setBadge(count) {
    if (!this.hasBadgeTarget) return;

    this.badgeTarget.textContent = count;
    this.badgeTarget.classList.toggle("hidden", count === 0);
  }

  messagesTargetConnected(element) {
    element.scrollTop = element.scrollHeight;
    this.markRead();
    this.updateSubmit();
    if (!element.dataset.stream) return;

    consumer ||= createConsumer();
    element.subscription = consumer.subscriptions.create(
      { channel: "CmAdmin::CtBotChannel", stream: element.dataset.stream },
      { received: (data) => this.renderMessage(element, data) }
    );
  }

  messagesTargetDisconnected(element) {
    element.subscription?.unsubscribe();
  }

  renderMessage(element, { id, html }) {
    if (!element.isConnected) return;

    const existing = document.getElementById(id);
    if (existing) {
      existing.outerHTML = html;
    } else {
      element.insertAdjacentHTML("beforeend", html);
    }
    element.scrollTop = element.scrollHeight;
    this.markRead();
    this.updateSubmit();
  }

  get isPending() {
    return this.hasMessagesTarget && !!this.messagesTarget.querySelector("[data-pending]");
  }

  updateSubmit() {
    if (this.hasSubmitTarget) this.submitTarget.disabled = this.isPending;
  }

  markRead() {
    if (!this.isOpen || document.hidden || !this.hasMessagesTarget) return;

    const { readUrl } = this.messagesTarget.dataset;
    const unread = this.messagesTarget.querySelectorAll("[data-unread]");
    if (!readUrl || unread.length === 0) return;

    unread.forEach((message) => message.removeAttribute("data-unread"));
    fetch(readUrl, {
      method: "PATCH",
      headers: {
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')
          ?.content
      }
    });
  }

  inputTargetConnected(element) {
    if (this.isOpen) requestAnimationFrame(() => element.focus());
  }

  captureScroll(event) {
    if (this.isMessagesPageFrame(event.target) && this.hasMessagesTarget) {
      this.scrollOffset =
        this.messagesTarget.scrollHeight - this.messagesTarget.scrollTop;
    }
  }

  restoreScroll(event) {
    if (
      this.isMessagesPageFrame(event.target) &&
      this.hasMessagesTarget &&
      this.scrollOffset != null
    ) {
      this.messagesTarget.scrollTop =
        this.messagesTarget.scrollHeight - this.scrollOffset;
      this.scrollOffset = null;
    }
    this.markRead();
  }

  isMessagesPageFrame(element) {
    return element.id?.startsWith("chat_widget_messages_page_");
  }

  toggle() {
    this.element.classList.toggle("chat-widget--open");
    if (this.isOpen && this.hasInputTarget) {
      requestAnimationFrame(() => this.inputTarget.focus());
    }
    this.markRead();
  }

  toggleExpand() {
    this.element.classList.toggle("chat-widget--expanded");
  }

  onInputKeydown(event) {
    if (event.key !== "Enter" || event.shiftKey || event.isComposing) return;
    const forceSubmit = event.metaKey || event.ctrlKey;
    if (!forceSubmit && this.isInMultilineBlock(event.currentTarget)) return;

    event.preventDefault();
    event.stopPropagation();
    event.currentTarget.closest("form").requestSubmit();
  }

  isInMultilineBlock(element) {
    const { editor, selection } = element;
    if (!editor || !selection) return false;

    return editor.getEditorState().read(
      () => !!selection.isInsideList || selection.isInsideCodeBlock
    );
  }

  send(event) {
    const hasFiles = this.hasFilesTarget && this.filesTarget.files.length > 0;
    if (this.isPending || (this.inputTarget.isBlank && !hasFiles)) event.preventDefault();
  }

  get isOpen() {
    return this.element.classList.contains("chat-widget--open");
  }
}
