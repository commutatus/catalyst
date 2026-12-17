import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["membersPanel", "messages"];

  messagesTargetConnected() {
    this.scrollToBottom();
  }

  toggleMembers(event) {
    event.preventDefault();
    this.membersPanelTarget.hidden = !this.membersPanelTarget.hidden;
  }

  scrollToBottom() {
    if (!this.hasMessagesTarget) return;
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight;
  }
}
