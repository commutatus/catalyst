import { Controller } from "@hotwired/stimulus";

import getConsumer from "catalyst/modules/cable";

const MAX_DURATION_MS = 5 * 60 * 1000;
const TRANSCRIPTION_TIMEOUT_MS = 2 * 60 * 1000;
const SAMPLE_INTERVAL_MS = 60;
const BAR_WIDTH = 2;
const BAR_GAP = 2;
const MAX_SAMPLES = 300;
const DEFAULT_ERROR = "Transcription failed. Please try again.";
const EXTENSIONS = {
  webm: "webm",
  ogg: "ogg",
  mp4: "m4a",
  mpeg: "mp3",
  wav: "wav",
};

export default class extends Controller {
  static targets = ["input", "waveform", "timer", "error"];
  static values = { url: String, stream: String };

  connect() {
    this.state = "idle";
  }

  disconnect() {
    this.abortController?.abort();
    this.clearPending();
    this.subscription?.unsubscribe();
    this.subscription = this.subscribed = null;
    this.discardRecording();
  }

  get state() {
    return this.element.dataset.voiceState;
  }

  set state(value) {
    this.element.dataset.voiceState = value;
  }

  async start() {
    if (this.state !== "idle" || this.starting) return;
    if (!navigator.mediaDevices?.getUserMedia || !window.MediaRecorder) {
      return this.fail("Voice input isn't supported in this browser.");
    }

    this.starting = true;
    try {
      this.stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    } catch {
      return this.fail("Microphone access was denied.");
    } finally {
      this.starting = false;
    }
    if (!this.element.isConnected) return this.releaseMedia();

    this.audio = null;
    this.chunks = [];
    this.recorder = new MediaRecorder(this.stream);
    this.recorder.addEventListener(
      "dataavailable",
      ({ data }) => data.size && this.chunks.push(data),
    );
    this.recorder.start();
    this.startVisualizer();
    this.state = "recording";
    this.tick();
  }

  async confirm() {
    if (this.state !== "recording") return;

    const type = this.recorder.mimeType || "audio/webm";
    this.state = "transcribing";
    await this.stopRecorder();
    this.audio = new Blob(this.chunks, { type });
    this.chunks = [];
    this.transcribe();
  }

  cancel() {
    this.clearPending();
    this.discardRecording();
    this.audio = null;
    this.state = "idle";
  }

  retry() {
    if (this.state !== "failed") return;
    if (this.audio) return this.transcribe();

    this.state = "idle";
    this.start();
  }

  guardSubmit(event) {
    if (this.state === "idle") return;

    event.preventDefault();
    event.stopImmediatePropagation();
  }

  async transcribe() {
    this.state = "transcribing";
    const requestId = this.generateRequestId();
    this.requestId = requestId;
    this.timeout = setTimeout(
      () => this.fail(DEFAULT_ERROR),
      TRANSCRIPTION_TIMEOUT_MS,
    );
    const body = new FormData();
    body.append(
      "audio",
      this.audio,
      `recording.${this.extensionFor(this.audio.type)}`,
    );
    body.append("request_id", requestId);
    this.abortController = new AbortController();

    try {
      await this.subscribe();
      const response = await fetch(this.urlValue, {
        method: "POST",
        body,
        signal: this.abortController.signal,
        headers: {
          Accept: "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')
            ?.content,
        },
      });
      if (!response.ok) {
        const { error } = await response.json().catch(() => ({}));
        if (this.requestId === requestId) this.fail(error || DEFAULT_ERROR);
      }
    } catch (error) {
      if (error.name !== "AbortError" && this.requestId === requestId)
        this.fail(DEFAULT_ERROR);
    }
  }

  subscribe() {
    if (this.subscribed) return this.subscribed;

    this.subscribed = new Promise((resolve, reject) => {
      this.subscription = getConsumer().subscriptions.create(
        {
          channel: "Catalyst::CtBotTranscriptionChannel",
          stream: this.streamValue,
        },
        {
          connected: resolve,
          rejected: () => {
            this.subscription = this.subscribed = null;
            reject(new Error("Subscription rejected"));
          },
          received: (data) => this.received(data),
        },
      );
    });
    return this.subscribed;
  }

  received({ request_id: requestId, id, text }) {
    if (!requestId || requestId !== this.requestId) return;

    this.clearPending();
    if (!text?.trim()) return this.fail(DEFAULT_ERROR);

    this.appendText(text.trim());
    this.addTranscriptionId(id);
    this.audio = null;
    this.state = "idle";
  }

  addTranscriptionId(id) {
    if (!id) return;

    const input = document.createElement("input");
    input.type = "hidden";
    input.name = "ct_bot_message[ct_bot_transcription_ids][]";
    input.value = id;
    this.element.appendChild(input);
  }

  clearPending() {
    clearTimeout(this.timeout);
    this.requestId = null;
  }

  generateRequestId() {
    return (
      crypto.randomUUID?.() ||
      `${Date.now()}-${Math.random().toString(36).slice(2)}`
    );
  }

  appendText(text) {
    if (!this.hasInputTarget) return;

    const input = this.inputTarget;
    const escaped = this.escapeHtml(text);
    if (input.isBlank) {
      input.value = `<p>${escaped}</p>`;
    } else if (input.value.trimEnd().endsWith("</p>")) {
      input.value = input.value.trimEnd().replace(/<\/p>$/, ` ${escaped}</p>`);
    } else {
      input.value = `${input.value}<p>${escaped}</p>`;
    }
    input.focus();
  }

  fail(message) {
    this.clearPending();
    this.discardRecording();
    this.errorTarget.textContent = message;
    this.state = "failed";
  }

  stopRecorder() {
    return new Promise((resolve) => {
      if (!this.recorder || this.recorder.state === "inactive")
        return resolve();

      this.recorder.addEventListener("stop", resolve, { once: true });
      this.recorder.stop();
    }).finally(() => this.releaseMedia());
  }

  discardRecording() {
    if (this.recorder?.state === "recording") this.recorder.stop();
    this.recorder = null;
    this.chunks = [];
    this.releaseMedia();
  }

  releaseMedia() {
    cancelAnimationFrame(this.frame);
    this.stream?.getTracks().forEach((track) => track.stop());
    this.audioContext?.close();
    this.stream = this.audioContext = this.analyser = null;
  }

  startVisualizer() {
    this.audioContext = new AudioContext();
    this.analyser = this.audioContext.createAnalyser();
    this.analyser.fftSize = 512;
    this.audioContext
      .createMediaStreamSource(this.stream)
      .connect(this.analyser);
    this.buffer = new Uint8Array(this.analyser.fftSize);
    this.samples = [];
    this.startedAt = this.lastSampleAt = performance.now();
  }

  tick = (now = performance.now()) => {
    const elapsed = now - this.startedAt;
    if (elapsed >= MAX_DURATION_MS) return this.confirm();

    this.timerTarget.textContent = this.formatDuration(elapsed);
    if (now - this.lastSampleAt >= SAMPLE_INTERVAL_MS) {
      this.samples.push(this.sampleLevel());
      if (this.samples.length > MAX_SAMPLES) this.samples.shift();
      this.lastSampleAt = now;
    }
    this.drawWaveform();
    this.frame = requestAnimationFrame(this.tick);
  };

  sampleLevel() {
    this.analyser.getByteTimeDomainData(this.buffer);
    const sumOfSquares = this.buffer.reduce(
      (sum, value) => sum + ((value - 128) / 128) ** 2,
      0,
    );
    return Math.min(1, Math.sqrt(sumOfSquares / this.buffer.length) * 4);
  }

  drawWaveform() {
    const canvas = this.waveformTarget;
    const { width, height } = canvas.getBoundingClientRect();
    const ratio = window.devicePixelRatio || 1;
    if (canvas.width !== Math.round(width * ratio))
      canvas.width = Math.round(width * ratio);
    if (canvas.height !== Math.round(height * ratio))
      canvas.height = Math.round(height * ratio);

    const context = canvas.getContext("2d");
    context.setTransform(ratio, 0, 0, ratio, 0, 0);
    context.clearRect(0, 0, width, height);
    context.fillStyle = getComputedStyle(canvas).color;

    const step = BAR_WIDTH + BAR_GAP;
    const samples = this.samples.slice(-Math.floor(width / step));
    samples.forEach((level, index) => {
      const barHeight = Math.max(BAR_WIDTH, level * height);
      const x = width - (samples.length - index) * step;
      context.fillRect(x, (height - barHeight) / 2, BAR_WIDTH, barHeight);
    });
  }

  formatDuration(milliseconds) {
    const totalSeconds = Math.floor(milliseconds / 1000);
    return `${Math.floor(totalSeconds / 60)}:${String(totalSeconds % 60).padStart(2, "0")}`;
  }

  extensionFor(mimeType) {
    return EXTENSIONS[mimeType.split(";")[0].split("/")[1]] || "webm";
  }

  escapeHtml(text) {
    const element = document.createElement("div");
    element.textContent = text;
    return element.innerHTML;
  }
}
