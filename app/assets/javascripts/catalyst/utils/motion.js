// Shared enter/leave animations, built on Motion's mini `animate()`
// (vendor/javascript/motion-mini.min.js). Import Motion only through this file
// so the library can be swapped or upgraded in one place.
//
//   import { enter, leave } from "catalyst/utils/motion";
//
//   panel.hidden = false;
//   enter(panel, "pop");
//
//   if (await leave(panel, "pop")) panel.hidden = true;
//
// `leave` resolves to false when a later `enter` or `leave` interrupted it, so
// the caller knows not to hide the element. The interrupting animation starts
// from wherever the element is, so reopening a closing panel reverses smoothly.
// With prefers-reduced-motion, nothing moves: both resolve at once.
import { animate } from "motion/mini";

const EASE_OUT = [0.16, 1, 0.3, 1];
const EASE_IN = [0.4, 0, 1, 1];

// Each preset is the hidden state; elements animate between it and their own
// styles. Set `transform-origin` in CSS for presets that scale.
export const presets = {
  fade: { opacity: 0 },
  pop: { opacity: 0, transform: "translateY(8px) scale(0.96)" },
  scale: { opacity: 0, transform: "scale(0.96)" },
  "slide-up": { opacity: 0, transform: "translateY(12px)" },
  "slide-down": { opacity: 0, transform: "translateY(-12px)" },
  "slide-left": { opacity: 0, transform: "translateX(12px)" },
  "slide-right": { opacity: 0, transform: "translateX(-12px)" },
};

const VISIBLE = { opacity: 1, transform: "none" };
const DEFAULTS = {
  enter: { duration: 0.2, ease: EASE_OUT },
  leave: { duration: 0.15, ease: EASE_IN },
};

const running = new WeakMap();

export function prefersReducedMotion() {
  return window.matchMedia("(prefers-reduced-motion: reduce)").matches;
}

export function enter(element, preset = "fade", options = {}) {
  const hidden = resolvePreset(preset);
  // Interrupted: carry on from the current value instead of jumping to hidden.
  const interrupted = running.has(element);
  const keyframes = {};
  for (const name of Object.keys(hidden)) {
    keyframes[name] = [interrupted ? null : hidden[name], VISIBLE[name]];
  }
  return run(element, keyframes, { ...DEFAULTS.enter, ...options });
}

export function leave(element, preset = "fade", options = {}) {
  const hidden = resolvePreset(preset);
  const keyframes = {};
  for (const name of Object.keys(hidden))
    keyframes[name] = [null, hidden[name]];
  return run(element, keyframes, { ...DEFAULTS.leave, ...options });
}

function resolvePreset(preset) {
  const keyframes = typeof preset === "string" ? presets[preset] : preset;
  if (!keyframes) throw new Error(`Unknown motion preset: ${preset}`);
  return keyframes;
}

function run(element, keyframes, options) {
  // Motion stops the previous animation but never settles its promise, so
  // settle it here.
  running.get(element)?.resolve(false);
  running.delete(element);

  if (prefersReducedMotion()) {
    clearStyles(element, keyframes);
    return Promise.resolve(true);
  }

  return new Promise((resolve) => {
    const entry = { resolve };
    running.set(element, entry);
    animate(element, keyframes, options).finished.then(() => {
      if (running.get(element) !== entry) return;
      running.delete(element);
      // Motion leaves the final keyframe inline; drop it so the element's own
      // CSS applies again (and a hidden element shows normally next time).
      clearStyles(element, keyframes);
      resolve(true);
    });
  });
}

function clearStyles(element, keyframes) {
  for (const name of Object.keys(keyframes)) element.style.removeProperty(name);
}
