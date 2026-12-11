import { Controller } from "@hotwired/stimulus";

import getConsumer from "catalyst/modules/cable";
import { enter, leave } from "catalyst/utils/motion";
import { hasPendingUploads } from "catalyst/utils/upload_form_state";

const TOOLTIP_CONFIG = { offset: [0, 6] };
const PANEL_HIDDEN = { opacity: 0, transform: "translateY(48px)" };

export default class extends Controller {
  static targets = [
    "messages",
    "input",
    "files",
    "submit",
    "badge",
    "toggle",
    "expand",
    "tooltip",
    "panel",
  ];

  connect() {
    // A Turbo cache snapshot can catch the panel mid-close.
    this.element.classList.remove("chat-widget--closing");
    this.markRead = this.markRead.bind(this);
    document.addEventListener("visibilitychange", this.markRead);
    if (!this.element.dataset.unreadStream) return;

    this.unreadSubscription = getConsumer().subscriptions.create(
      {
        channel: "Catalyst::CtBotUnreadChannel",
        stream: this.element.dataset.unreadStream,
      },
      {
        received: ({ count }) => {
          this.setBadge(count);
          this.refreshHistory();
        },
      },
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

  refreshHistory() {
    const frame = this.element.querySelector("turbo-frame#chat_widget");
    if (frame?.querySelector(".chat-widget__history-list")) frame.reload();
  }

  messagesTargetConnected(element) {
    this.scrollToBottom(element);
    this.markRead();
    this.updateSubmit();
    if (!element.dataset.stream) return;

    element.subscription = getConsumer().subscriptions.create(
      { channel: "Catalyst::CtBotChannel", stream: element.dataset.stream },
      { received: (data) => this.renderMessage(element, data) },
    );
  }

  messagesTargetDisconnected(element) {
    element.subscription?.unsubscribe();
  }

  renderMessage(element, { id, html }) {
    if (!element.isConnected) return;

    document.querySelector("#chat_widget_waiting")?.remove();
    const existing = document.querySelector(`#${CSS.escape(id)}`);
    if (existing) {
      // eslint-disable-next-line no-unsanitized/property -- server-rendered partial delivered over ActionCable, same trust as a Turbo Stream morph
      existing.outerHTML = html;
    } else {
      // eslint-disable-next-line no-unsanitized/method -- server-rendered partial delivered over ActionCable, same trust as a Turbo Stream morph
      element.insertAdjacentHTML("beforeend", html);
    }
    this.scrollToBottom(element);
    this.markRead();
    this.updateSubmit();
  }

  scrollToBottom(element) {
    element.scrollTop = element.scrollHeight;
    requestAnimationFrame(() => {
      if (element.isConnected) element.scrollTop = element.scrollHeight;
    });
  }

  get isPending() {
    return (
      this.hasMessagesTarget &&
      !!this.messagesTarget.querySelector("[data-pending]")
    );
  }

  updateSubmit() {
    if (!this.hasSubmitTarget) return;
    this.submitTarget.disabled = this.isPending || this.uploadsPending;
  }

  get uploadsPending() {
    const form = this.hasFilesTarget ? this.filesTarget.form : null;
    return !!form && hasPendingUploads(form);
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
          ?.content,
      },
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

  tooltipTargetConnected(element) {
    window.bootstrap?.Tooltip.getOrCreateInstance(element, TOOLTIP_CONFIG);
  }

  tooltipTargetDisconnected(element) {
    window.bootstrap?.Tooltip.getInstance(element)?.dispose();
  }

  toggleTargetConnected(element) {
    this.updateToggleTooltip(element);
  }

  expandTargetConnected(element) {
    this.updateExpandTooltip(element);
  }

  toggle() {
    if (this.isOpen) this.close();
    else this.open();
    if (this.hasToggleTarget) this.updateToggleTooltip(this.toggleTarget);
    if (this.isOpen) this.refreshHistory();
    if (this.isOpen && this.hasInputTarget) {
      requestAnimationFrame(() => this.inputTarget.focus());
    }
    this.markRead();
  }

  open() {
    this.element.classList.remove("chat-widget--closing");
    this.element.classList.add("chat-widget--open");
    enter(this.panelTarget, PANEL_HIDDEN, { duration: 0.3 });
  }

  async close() {
    this.element.classList.replace("chat-widget--open", "chat-widget--closing");
    if (await leave(this.panelTarget, PANEL_HIDDEN, { duration: 0.2 })) {
      this.element.classList.remove("chat-widget--closing");
    }
  }

  toggleExpand() {
    this.element.classList.toggle("chat-widget--expanded");
    if (this.hasExpandTarget) this.updateExpandTooltip(this.expandTarget);
  }

  updateToggleTooltip(element) {
    this.setTooltipTitle(
      element,
      this.isOpen ? "Close Catalyst AI" : "Ask Catalyst AI a Question!",
    );
  }

  updateExpandTooltip(element) {
    this.setTooltipTitle(
      element,
      this.element.classList.contains("chat-widget--expanded")
        ? "Minimise"
        : "Expand",
    );
  }

  setTooltipTitle(element, title) {
    element.setAttribute("data-bs-title", title);
    const tooltip = window.bootstrap?.Tooltip.getInstance(element);
    if (tooltip) {
      tooltip.dispose();
      window.bootstrap.Tooltip.getOrCreateInstance(element, TOOLTIP_CONFIG);
    }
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

    return editor
      .getEditorState()
      .read(() => !!selection.isInsideList || selection.isInsideCodeBlock);
  }

  send(event) {
    if (this.hasInputTarget && this.inputTarget.editor === undefined) {
      event.preventDefault();
      customElements
        .whenDefined("lexxy-editor")
        .then(() => this.inputTarget.closest("form").requestSubmit());
      return;
    }
    const hasFiles =
      this.hasFilesTarget &&
      (this.filesTarget.files.length > 0 || this.stagedFileCount > 0);
    if (
      this.isPending ||
      this.uploadsPending ||
      (this.inputTarget.isBlank && !hasFiles)
    )
      event.preventDefault();
  }

  get stagedFileCount() {
    const form = this.hasFilesTarget ? this.filesTarget.form : null;
    if (!form) return 0;
    return [...form.querySelectorAll('input[type="hidden"]')].filter(
      (input) => input.name === this.filesTarget.name,
    ).length;
  }

  get isOpen() {
    return this.element.classList.contains("chat-widget--open");
  }
}
