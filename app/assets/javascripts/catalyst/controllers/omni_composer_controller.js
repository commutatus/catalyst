import { Controller } from "@hotwired/stimulus";
import { DirectUpload } from "@rails/activestorage";
import intlTelInput from "intl-tel-input";

import { FileSizeValidator } from "catalyst/utils/file_size_validator";

const MAX_ATTACHMENT_BYTES = 10 * 1024 * 1024;

export default class extends Controller {
  static targets = [
    "form",
    "chips",
    "toInput",
    "toField",
    "ccRow",
    "bccRow",
    "subject",
    "body",
    "attachments",
    "attachmentList",
    "segmentCounter",
    "smsTo",
  ];
  static values = { channel: String, draftUrl: String, attachments: Array };

  connect() {
    this.chips = this.hasToFieldTarget
      ? Array.from(
          this.toFieldTarget.querySelectorAll('input[name="to[]"]'),
        ).map((input) => input.value)
      : [];
    this.uploadedFiles = this.attachmentsValue.map((data) => ({
      name: data.filename,
      signedId: data.signed_id,
    }));
    this.autosaveTimer = null;
    this.countSegments();
    this.initPhonePicker();
    this.renderAttachments();
  }

  initPhonePicker() {
    if (!this.hasSmsToTarget || this.smsToTarget.itiInstance) return;

    const input = this.smsToTarget;
    const iti = intlTelInput(input, {
      dropdownContainer: document.body,
      formatAsYouType: true,
      formatOnDisplay: true,
      strictMode: true,
      nationalMode: true,
      geoIpLookup: (callback) => {
        fetch("https://ipapi.co/json")
          .then((res) => res.json())
          .then((data) => callback(data.country_code))
          .catch(() => callback("us"));
      },
      loadUtils: () => import("intl-tel-input-utils"),
      initialCountry: "auto",
    });
    input.itiInstance = iti;

    if (input.value?.startsWith?.("+")) iti.setNumber(input.value);
  }

  countSegments() {
    if (!this.hasSegmentCounterTarget) return;
    const text = this.bodyTarget ? this.bodyTarget.value : "";
    if (!text) {
      this.segmentCounterTarget.textContent = "";
      return;
    }
    const unicode = /[\u0080-\uFFFF]/.test(text);
    const [single, multi] = unicode ? [70, 67] : [160, 153];
    const segments = text.length <= single ? 1 : Math.ceil(text.length / multi);
    this.segmentCounterTarget.textContent = `${text.length} chars • ${segments} segment${segments > 1 ? "s" : ""}`;
  }

  addChip(event) {
    if (event.key !== "Enter" && event.key !== ",") return;
    event.preventDefault();
    this.addChipsFrom(event.target);
    this.hideStartNew();
  }

  addChipsFrom(input) {
    const identifiers = this.chipIdentifiers(input);
    if (!identifiers.length) return;
    identifiers.forEach((identifier) => this.chips.push(identifier));
    this.renderChips();
    input.value = "";
  }

  chipIdentifiers(input) {
    const value = input.value.trim();
    if (!value) return [];
    if (input.itiInstance)
      return this.phoneIdentifiers(input.itiInstance, value);
    return value
      .split(",")
      .map((part) => part.trim())
      .filter(Boolean);
  }

  phoneIdentifiers(iti, value) {
    if (!value.includes(",")) {
      const normalized = iti.getNumber();
      return normalized ? [normalized] : [];
    }
    const dialCode = `+${iti.getSelectedCountryData().dialCode}`;
    return value
      .split(",")
      .map((part) => {
        const number = part.trim();
        if (!number) return null;
        return number.startsWith("+")
          ? number
          : `${dialCode}${number.replace(/[^0-9]/g, "")}`;
      })
      .filter(Boolean);
  }

  removeChip(event) {
    event.preventDefault();
    const chip = event.target.closest(".chip");
    const identifier = chip.dataset.identifier;
    this.chips = this.chips.filter((c) => c !== identifier);
    this.renderChips();
    this.autosave();
  }

  renderChips() {
    this.chipsTarget.replaceChildren(
      ...this.chips.map((identifier) => {
        const chip = this.buildChip(
          identifier,
          `Remove ${identifier}`,
          "removeChip",
        );
        chip.dataset.identifier = identifier;
        return chip;
      }),
    );
    this.toFieldTarget.replaceChildren(
      ...this.chips.map((identifier) => this.hiddenInput("to[]", identifier)),
    );
  }

  buildChip(text, dismissLabel, dismissAction, icon = null) {
    const chip = document.createElement("span");
    chip.className = "chip";
    if (icon) chip.append(this.icon(`${icon} chip-icon`));
    const dismiss = document.createElement("button");
    dismiss.type = "button";
    dismiss.className = "chip-dismiss";
    dismiss.setAttribute("aria-label", dismissLabel);
    dismiss.dataset.action = `omni-composer#${dismissAction}`;
    dismiss.append(this.icon("fa-solid fa-xmark"));
    chip.append(text, dismiss);
    return chip;
  }

  icon(className) {
    const icon = document.createElement("i");
    icon.className = className;
    icon.setAttribute("aria-hidden", "true");
    return icon;
  }

  hiddenInput(name, value) {
    const input = document.createElement("input");
    input.type = "hidden";
    input.name = name;
    input.value = value;
    return input;
  }

  toggleCc(event) {
    this.toggleRow(event.currentTarget, this.ccRowTarget);
  }
  toggleBcc(event) {
    this.toggleRow(event.currentTarget, this.bccRowTarget);
  }

  toggleRow(button, row) {
    row.hidden = !row.hidden;
    button.classList.toggle("active", !row.hidden);
    button.setAttribute("aria-pressed", String(!row.hidden));
    if (!row.hidden) row.querySelector("input")?.focus();
  }

  hideStartNew() {
    const link = this.element.querySelector(".cm-omni-inbox__start-new");
    if (link) link.hidden = true;
  }

  uploadAttachments(event) {
    const input = event.target;
    const { isValid, oversizedFiles } = FileSizeValidator.validateMultipleFiles(
      input.files,
      MAX_ATTACHMENT_BYTES,
    );
    if (!isValid) {
      FileSizeValidator.showFileSizeError(
        MAX_ATTACHMENT_BYTES,
        oversizedFiles.length,
      );
      const kept = new DataTransfer();
      Array.from(input.files)
        .filter((file) =>
          FileSizeValidator.validateFileSize(file, MAX_ATTACHMENT_BYTES),
        )
        .forEach((file) => kept.items.add(file));
      input.files = kept.files;
    }
    const url =
      input.dataset.directUploadUrl || "/rails/active_storage/direct_uploads";
    const files = Array.from(input.files);
    if (files.length === 0) {
      input.value = "";
      return;
    }
    let pending = files.length;
    files.forEach((file) => {
      const upload = new DirectUpload(file, url, this);
      upload.create((error, blob) => {
        if (error) {
          console.error(`Direct upload failed for ${file.name}`, error);
        } else {
          this.uploadedFiles.push({
            name: file.name,
            signedId: blob.signed_id,
          });
          this.renderAttachments();
          this.autosave();
        }
        if (--pending === 0) input.value = "";
      });
    });
  }

  removeAttachment(event) {
    event.preventDefault();
    this.uploadedFiles.splice(Number(event.currentTarget.dataset.index), 1);
    this.renderAttachments();
    this.autosave();
  }

  renderAttachments() {
    if (!this.hasAttachmentListTarget) return;
    this.attachmentListTarget.replaceChildren(
      ...this.uploadedFiles.map((file, index) => {
        const chip = this.buildChip(
          file.name,
          `Remove ${file.name}`,
          "removeAttachment",
          "fa-regular fa-paperclip",
        );
        chip.querySelector(".chip-dismiss").dataset.index = index;
        return chip;
      }),
    );

    this.formTarget
      .querySelectorAll('input[name="attachment_signed_ids[]"]')
      .forEach((input) => input.remove());
    this.uploadedFiles.forEach((file) =>
      this.formTarget.appendChild(
        this.hiddenInput("attachment_signed_ids[]", file.signedId),
      ),
    );
  }

  autosave() {
    if (!this.draftUrlValue) return;
    clearTimeout(this.autosaveTimer);
    this.autosaveTimer = setTimeout(() => {
      const formData = new FormData();
      formData.append("channel", this.channelValue);
      formData.append(
        "subject",
        this.hasSubjectTarget ? this.subjectTarget.value : "",
      );
      formData.append("body", this.bodyTarget.value);
      this.chips.forEach((identifier) => formData.append("to[]", identifier));
      this.appendRecipient(formData, "cc[]", this.ccRowTarget);
      this.appendRecipient(formData, "bcc[]", this.bccRowTarget);
      this.uploadedFiles.forEach((file) =>
        formData.append("attachment_signed_ids[]", file.signedId),
      );
      fetch(this.draftUrlValue, {
        method: "PUT",
        body: formData,
        headers: {
          "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")
            .content,
        },
      });
    }, 1000);
  }

  appendRecipient(formData, name, row) {
    if (!row) return;
    const input = row.querySelector(`input[name="${name}"]`);
    if (input && input.value.trim()) formData.append(name, input.value);
  }

  submit(event) {
    if (this.hasToInputTarget && this.toInputTarget.value.trim())
      this.addChipsFrom(this.toInputTarget);
    if (this.hasSmsToTarget) {
      if (this.hasToFieldTarget) {
        this.addChipsFrom(this.smsToTarget);
      } else if (this.smsToTarget.itiInstance) {
        const number = this.smsToTarget.itiInstance.getNumber();
        if (number) this.smsToTarget.value = number;
      }
    }
    if (
      this.bodyTarget &&
      !this.bodyTarget.value.trim() &&
      this.uploadedFiles.length === 0
    )
      event.preventDefault();
  }
}
